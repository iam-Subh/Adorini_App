import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, type TestingModule } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { DataSource, QueryFailedError } from 'typeorm';

import { UsersService, deletedPhonePlaceholder } from './users.service';
import {
  Address,
  CartItem,
  Order,
  RefreshToken,
  Referral,
  ReturnRequest,
  Review,
  User,
  WishlistItem,
} from '../../../database/entities';
import { ReferralStatus } from '../../../common/enums/domain.enums';
import { StorageService } from '../../../providers/storage/storage.service';

function uniqueViolation(): QueryFailedError {
  const error = new QueryFailedError('UPDATE', [], new Error('duplicate key'));
  (error as QueryFailedError & { code?: string }).code = '23505';
  return error;
}

function makeUser(overrides: Partial<User> = {}): User {
  return {
    id: 'user-1',
    phone: '919876543210',
    email: null,
    fullName: null,
    gender: null,
    profilePhotoKey: null,
    googleId: null,
    isPhoneVerified: true,
    isAdmin: false,
    referralCode: null,
    createdAt: new Date(),
    updatedAt: new Date(),
    ...overrides,
  } as User;
}

describe('UsersService', () => {
  let service: UsersService;
  let usersFindOne: jest.Mock;
  let usersSave: jest.Mock;
  let usersUpdate: jest.Mock;
  let referralsFind: jest.Mock;
  let storage: { uploadFile: jest.Mock; deleteFile: jest.Mock };
  let manager: {
    findOne: jest.Mock;
    count: jest.Mock;
    find: jest.Mock;
    delete: jest.Mock;
    save: jest.Mock;
  };

  beforeEach(async () => {
    usersFindOne = jest.fn().mockResolvedValue(makeUser());
    usersSave = jest.fn().mockImplementation((u: User) => Promise.resolve(u));
    usersUpdate = jest.fn().mockResolvedValue({ affected: 1 });
    referralsFind = jest.fn().mockResolvedValue([]);
    storage = {
      uploadFile: jest.fn().mockResolvedValue('https://cdn.example.com/uploaded.jpg'),
      deleteFile: jest.fn().mockResolvedValue(undefined),
    };
    manager = {
      findOne: jest.fn().mockResolvedValue(makeUser()),
      count: jest.fn().mockResolvedValue(0),
      find: jest.fn().mockResolvedValue([]),
      delete: jest.fn().mockResolvedValue({ affected: 0 }),
      save: jest.fn().mockImplementation((_entity: unknown, u: User) => Promise.resolve(u)),
    };

    const module: TestingModule = await Test.createTestingModule({
      providers: [
        UsersService,
        {
          provide: getRepositoryToken(User),
          useValue: { findOne: usersFindOne, save: usersSave, update: usersUpdate },
        },
        { provide: getRepositoryToken(Referral), useValue: { find: referralsFind } },
        { provide: StorageService, useValue: storage },
        {
          provide: DataSource,
          useValue: {
            transaction: jest.fn((work: (m: typeof manager) => unknown) => work(manager)),
          },
        },
      ],
    }).compile();

    service = module.get(UsersService);
  });

  describe('getProfile', () => {
    it('returns the public shape, not the entity', async () => {
      usersFindOne.mockResolvedValue(makeUser({ googleId: 'g-1', isAdmin: true }));

      const profile = await service.getProfile('user-1');

      expect(profile.hasGoogleLinked).toBe(true);
      // isAdmin is internal — it must not leak into a buyer-facing payload.
      expect(profile).not.toHaveProperty('isAdmin');
      expect(profile).not.toHaveProperty('referralCode');
    });

    it('404s when the account is gone', async () => {
      // Reachable with a still-valid access token for a deleted account: the
      // token is stateless and outlives deletion by up to 15 minutes.
      usersFindOne.mockResolvedValue(null);

      await expect(service.getProfile('user-1')).rejects.toThrow(NotFoundException);
    });
  });

  describe('updateProfile', () => {
    it('updates only the fields provided', async () => {
      const user = makeUser({ fullName: 'Old Name', gender: 'female' });
      usersFindOne.mockResolvedValue(user);

      await service.updateProfile('user-1', { fullName: 'New Name' });

      expect(user.fullName).toBe('New Name');
      expect(user.gender).toBe('female');
    });

    it('clears a field when null is sent explicitly', async () => {
      const user = makeUser({ fullName: 'Old Name' });
      usersFindOne.mockResolvedValue(user);

      await service.updateProfile('user-1', { fullName: null });

      expect(user.fullName).toBeNull();
    });

    it('reports an email collision as a conflict, not a 500', async () => {
      usersSave.mockRejectedValue(uniqueViolation());

      await expect(service.updateProfile('user-1', { email: 'taken@example.com' })).rejects.toThrow(
        ConflictException,
      );
    });

    it('cannot change the phone number', async () => {
      const user = makeUser();
      usersFindOne.mockResolvedValue(user);

      // Phone identifies the account; changing it is an OTP-verified flow.
      await service.updateProfile('user-1', {
        phone: '919999999999',
      } as unknown as { fullName?: string });

      expect(user.phone).toBe('919876543210');
    });
  });

  describe('getOrCreateReferralCode', () => {
    it('returns the existing code without minting a new one', async () => {
      usersFindOne.mockResolvedValue(makeUser({ referralCode: 'EXISTING' }));

      await expect(service.getOrCreateReferralCode('user-1')).resolves.toEqual({
        referralCode: 'EXISTING',
      });
      expect(usersUpdate).not.toHaveBeenCalled();
    });

    it('mints a code on first request', async () => {
      const { referralCode } = await service.getOrCreateReferralCode('user-1');

      expect(referralCode).toHaveLength(8);
      expect(usersUpdate).toHaveBeenCalledWith({ id: 'user-1' }, { referralCode });
    });

    it('avoids characters that get misread when a code is shared', async () => {
      // Codes are read aloud and typed from screenshots; O/0 and I/1/L cost a
      // referral credit and a support message every time they are confused.
      for (let i = 0; i < 40; i++) {
        const { referralCode } = await service.getOrCreateReferralCode('user-1');
        expect(referralCode).toMatch(/^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8}$/);
      }
    });

    it('retries on a collision', async () => {
      usersUpdate.mockRejectedValueOnce(uniqueViolation()).mockResolvedValueOnce({ affected: 1 });

      await expect(service.getOrCreateReferralCode('user-1')).resolves.toHaveProperty(
        'referralCode',
      );
      expect(usersUpdate).toHaveBeenCalledTimes(2);
    });

    it('gives up rather than looping forever', async () => {
      usersUpdate.mockRejectedValue(uniqueViolation());

      await expect(service.getOrCreateReferralCode('user-1')).rejects.toThrow(
        /unique referral code/i,
      );
    });
  });

  describe('listReferrals', () => {
    it('returns status and amounts but never identifies the referee', async () => {
      // Sharing a code does not entitle you to the contact details of everyone
      // who used it.
      referralsFind.mockResolvedValue([
        {
          id: 'ref-1',
          status: ReferralStatus.PENDING,
          creditPaise: 10000,
          createdAt: new Date(),
          creditedAt: null,
          refereePhone: '919876500001',
          refereeId: 'user-2',
        },
      ]);

      const [summary] = await service.listReferrals('user-1');

      expect(summary.status).toBe(ReferralStatus.PENDING);
      expect(summary).not.toHaveProperty('refereePhone');
      expect(summary).not.toHaveProperty('refereeId');
    });

    it('scopes the query to the caller', async () => {
      await service.listReferrals('user-1');

      expect(referralsFind).toHaveBeenCalledWith(
        expect.objectContaining({ where: { referrerId: 'user-1' } }),
      );
    });
  });

  describe('updateAvatar', () => {
    const file = (mimetype: string, buffer = Buffer.from('img')) =>
      ({ mimetype, buffer }) as Express.Multer.File;

    it('404s when the account is gone', async () => {
      usersFindOne.mockResolvedValue(null);

      await expect(service.updateAvatar('user-1', file('image/jpeg'))).rejects.toThrow(
        NotFoundException,
      );
      expect(storage.uploadFile).not.toHaveBeenCalled();
    });

    it('uploads to a deterministic per-user key derived from the mimetype', async () => {
      await service.updateAvatar('user-1', file('image/png'));

      expect(storage.uploadFile).toHaveBeenCalledWith(
        'avatars/user-1.png',
        expect.any(Buffer),
        'image/png',
      );
    });

    it('points the profile at the uploaded key', async () => {
      const user = makeUser({ profilePhotoKey: null });
      usersFindOne.mockResolvedValue(user);

      await service.updateAvatar('user-1', file('image/jpeg'));

      expect(user.profilePhotoKey).toBe('avatars/user-1.jpg');
    });

    it('uploads before touching the profile, so a failed upload changes nothing', async () => {
      const user = makeUser();
      usersFindOne.mockResolvedValue(user);
      storage.uploadFile.mockRejectedValue(new Error('R2 unavailable'));

      await expect(service.updateAvatar('user-1', file('image/jpeg'))).rejects.toThrow(
        'R2 unavailable',
      );
      expect(usersSave).not.toHaveBeenCalled();
    });
  });

  describe('deleteAccount', () => {
    it('anonymises the user and removes personal rows', async () => {
      manager.findOne.mockResolvedValue(
        makeUser({
          email: 'a@b.com',
          fullName: 'Priya',
          googleId: 'g-1',
          referralCode: 'ABCD2345',
          profilePhotoKey: 'avatars/user-1.jpg',
        }),
      );
      manager.find.mockResolvedValue([{ id: 'm-1', objectKey: 'reviews/p.jpg' }]);

      await service.deleteAccount('user-1');

      const saved = (manager.save.mock.calls as [unknown, User][])[0][1];
      expect(saved.phone).toBe(deletedPhonePlaceholder('user-1'));
      expect(saved.phone).not.toMatch(/^\d+$/);
      expect(saved.email).toBeNull();
      expect(saved.fullName).toBeNull();
      expect(saved.googleId).toBeNull();
      expect(saved.referralCode).toBeNull();
      expect(saved.profilePhotoKey).toBeNull();
      expect(saved.isPhoneVerified).toBe(false);

      const deletedEntities = (manager.delete.mock.calls as [unknown, unknown][]).map(
        (call) => call[0],
      );
      expect(deletedEntities).toEqual(
        expect.arrayContaining([Review, Address, CartItem, WishlistItem, RefreshToken]),
      );
      expect(storage.deleteFile).toHaveBeenCalledWith('reviews/p.jpg');
      expect(storage.deleteFile).toHaveBeenCalledWith('avatars/user-1.jpg');
    });

    it('refuses while an order is still in fulfilment', async () => {
      manager.count.mockImplementation((entity: unknown) =>
        Promise.resolve(entity === Order ? 1 : 0),
      );

      await expect(service.deleteAccount('user-1')).rejects.toBeInstanceOf(ConflictException);
      expect(manager.save).not.toHaveBeenCalled();
      expect(manager.delete).not.toHaveBeenCalled();
    });

    it('refuses while a return is still open', async () => {
      manager.count.mockImplementation((entity: unknown) =>
        Promise.resolve(entity === ReturnRequest ? 1 : 0),
      );

      await expect(service.deleteAccount('user-1')).rejects.toBeInstanceOf(ConflictException);
      expect(manager.save).not.toHaveBeenCalled();
    });

    it('404s when the account is already gone', async () => {
      manager.findOne.mockResolvedValue(null);

      await expect(service.deleteAccount('user-1')).rejects.toBeInstanceOf(NotFoundException);
    });

    it('still succeeds when a stored file cannot be removed', async () => {
      manager.findOne.mockResolvedValue(makeUser({ profilePhotoKey: 'avatars/user-1.jpg' }));
      storage.deleteFile.mockRejectedValue(new Error('R2 down'));

      await expect(service.deleteAccount('user-1')).resolves.toBeUndefined();
    });

    it('builds a placeholder that fits the phone column and is unique per user', () => {
      const a = deletedPhonePlaceholder('3f2b1c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d');
      const b = deletedPhonePlaceholder('9a8b7c6d-5e4f-4a3b-8c1d-0e9f8a7b6c5d');
      expect(a.length).toBeLessThanOrEqual(15);
      expect(a).not.toBe(b);
    });
  });
});
