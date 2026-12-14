import { ConflictException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import * as crypto from 'crypto';
import { DataSource, In, IsNull, Not, QueryFailedError, Repository } from 'typeorm';

import {
  Address,
  CartItem,
  MediaAsset,
  Order,
  RefreshToken,
  Referral,
  ReturnRequest,
  Review,
  User,
  WishlistItem,
} from '../../../database/entities';
import { toPublicUser, type PublicUser } from '../../auth/services/auth.service';
import { OrderStatus, ReturnStatus, type ReferralStatus } from '../../../common/enums/domain.enums';
import { StorageService } from '../../../providers/storage/storage.service';

const AVATAR_MIME_EXTENSIONS: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

const PG_UNIQUE_VIOLATION = '23505';

/**
 * Orders still moving through fulfilment. Deleting the account mid-flight
 * would strand a parcel, a COD confirmation or a refund with nobody to reach,
 * so deletion waits until every order is delivered or cancelled.
 */
const ACTIVE_ORDER_STATUSES: OrderStatus[] = [
  OrderStatus.ORDERED,
  OrderStatus.PENDING_VERIFICATION,
  OrderStatus.CONFIRMED,
  OrderStatus.SHIPPED,
  OrderStatus.DELIVERY_FAILED,
];

/** Returns whose refund has not been settled yet. */
const OPEN_RETURN_STATUSES: ReturnStatus[] = [ReturnStatus.REQUESTED, ReturnStatus.APPROVED];

/**
 * Referral-code alphabet with visually ambiguous characters removed.
 *
 * Codes get read aloud, texted, and typed from screenshots, so `0`/`O` and
 * `1`/`I`/`L` are excluded — a code that is routinely mistyped costs a referral
 * credit and generates a support message.
 */
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 8;
const MAX_CODE_ATTEMPTS = 5;

export interface ReferralSummary {
  id: string;
  status: ReferralStatus;
  creditPaise: number;
  createdAt: Date;
  creditedAt: Date | null;
}

export interface UpdateProfileInput {
  fullName?: string | null;
  email?: string | null;
  gender?: string | null;
  profilePhotoKey?: string | null;
}

@Injectable()
export class UsersService {
  private readonly logger = new Logger(UsersService.name);

  constructor(
    @InjectRepository(User) private readonly users: Repository<User>,
    @InjectRepository(Referral) private readonly referrals: Repository<Referral>,
    private readonly storage: StorageService,
    private readonly dataSource: DataSource,
  ) {}

  async getProfile(userId: string): Promise<PublicUser> {
    return toPublicUser(await this.requireUser(userId));
  }

  /**
   * Updates editable profile fields.
   *
   * `phone` is deliberately absent: it is the account's identity, and changing
   * it has to go through OTP verification of the new number rather than a
   * profile PATCH.
   */
  async updateProfile(userId: string, input: UpdateProfileInput): Promise<PublicUser> {
    const user = await this.requireUser(userId);

    // Only apply keys actually present, so a PATCH omitting a field leaves it
    // alone while one explicitly sending null clears it.
    if ('fullName' in input) user.fullName = input.fullName ?? null;
    if ('gender' in input) user.gender = input.gender ?? null;
    if ('profilePhotoKey' in input) user.profilePhotoKey = input.profilePhotoKey ?? null;
    if ('email' in input) user.email = input.email ?? null;

    try {
      return toPublicUser(await this.users.save(user));
    } catch (error) {
      if (isUniqueViolation(error)) {
        // `users.email` is partial-unique. Named explicitly rather than left to
        // the filter's generic "already in use", so the client can point at the
        // right field.
        throw new ConflictException({
          code: 'EMAIL_IN_USE',
          message: 'That email address is already in use.',
        });
      }
      throw error;
    }
  }

  /**
   * Uploads a new profile photo and points the account at it.
   *
   * A deterministic key (`avatars/{userId}.{ext}`) rather than a random one —
   * uploading again overwrites the same object, so there is no orphaned
   * previous avatar to separately track and delete. Uploaded before the
   * profile is touched, so a failed upload never leaves the account pointing
   * at a key that does not exist.
   */
  async updateAvatar(userId: string, file: Express.Multer.File): Promise<PublicUser> {
    await this.requireUser(userId);

    const extension = AVATAR_MIME_EXTENSIONS[file.mimetype] ?? 'jpg';
    const objectKey = `avatars/${userId}.${extension}`;
    await this.storage.uploadFile(objectKey, file.buffer, file.mimetype);

    return this.updateProfile(userId, { profilePhotoKey: objectKey });
  }

  /**
   * Returns the user's referral code, minting one on first request.
   *
   * Minted lazily rather than at signup because most accounts never share a
   * code, and every unused code still occupies the unique index.
   */
  async getOrCreateReferralCode(userId: string): Promise<{ referralCode: string }> {
    const user = await this.requireUser(userId);

    if (user.referralCode) {
      return { referralCode: user.referralCode };
    }

    for (let attempt = 0; attempt < MAX_CODE_ATTEMPTS; attempt++) {
      const candidate = generateReferralCode();

      try {
        await this.users.update({ id: userId }, { referralCode: candidate });
        return { referralCode: candidate };
      } catch (error) {
        if (!isUniqueViolation(error)) {
          throw error;
        }
        // Collision against the partial unique index — vanishingly unlikely at
        // 31^8, but retried rather than assumed away.
        this.logger.warn(`Referral code collision on attempt ${attempt + 1}`);
      }
    }

    throw new Error('Could not allocate a unique referral code');
  }

  /**
   * The referrals this user has made.
   *
   * Returns status and amounts only — never the referee's phone or name.
   * Someone who shares a code is not entitled to the contact details of
   * everyone who used it.
   */
  async listReferrals(userId: string): Promise<ReferralSummary[]> {
    const rows = await this.referrals.find({
      where: { referrerId: userId },
      order: { createdAt: 'DESC' },
    });

    return rows.map((row) => ({
      id: row.id,
      status: row.status,
      creditPaise: row.creditPaise,
      createdAt: row.createdAt,
      creditedAt: row.creditedAt,
    }));
  }

  /**
   * Deletes the signed-in account (App Store guideline 5.1.1(v)).
   *
   * The `users` row itself is anonymised rather than removed: `orders.user_id`
   * is `ON DELETE RESTRICT` because invoices and GST records must outlive the
   * account. Everything personal goes — name, email, Google link, phone,
   * avatar, addresses, cart, wishlist, reviews and every session. The phone is
   * replaced by a unique placeholder that can never receive an OTP, so the
   * number is free to sign up again as a brand-new account.
   *
   * Refused with 409 while an order is still in fulfilment or a return is
   * still open, so a refund or parcel never ends up with nobody to reach.
   */
  async deleteAccount(userId: string): Promise<void> {
    const objectKeys = await this.dataSource.transaction(async (manager) => {
      const user = await manager.findOne(User, {
        where: { id: userId },
        lock: { mode: 'pessimistic_write' },
      });

      if (!user) {
        throw new NotFoundException('Account no longer exists');
      }

      const activeOrders = await manager.count(Order, {
        where: { userId, status: In(ACTIVE_ORDER_STATUSES) },
      });
      if (activeOrders > 0) {
        throw new ConflictException({
          code: 'ACCOUNT_HAS_ACTIVE_ORDERS',
          message:
            'You have orders that are still being processed. Please wait until they are delivered or cancel them, then try again.',
        });
      }

      const openReturns = await manager.count(ReturnRequest, {
        where: { userId, status: In(OPEN_RETURN_STATUSES) },
      });
      if (openReturns > 0) {
        throw new ConflictException({
          code: 'ACCOUNT_HAS_OPEN_RETURNS',
          message:
            'You have a return that is still being processed. Please try again once it is completed.',
        });
      }

      // Collected before the rows go, so the files can be removed from storage
      // once the transaction has committed.
      const reviewMedia = await manager.find(MediaAsset, {
        where: { uploadedByUserId: userId, reviewId: Not(IsNull()) },
        select: { id: true, objectKey: true },
      });
      const keys = reviewMedia.map((media) => media.objectKey);
      if (user.profilePhotoKey) keys.push(user.profilePhotoKey);

      // Review media cascades with its review.
      await manager.delete(Review, { userId });
      await manager.delete(Address, { userId });
      await manager.delete(CartItem, { userId });
      await manager.delete(WishlistItem, { userId });
      await manager.delete(RefreshToken, { userId });

      user.phone = deletedPhonePlaceholder(user.id);
      user.email = null;
      user.fullName = null;
      user.gender = null;
      user.profilePhotoKey = null;
      user.googleId = null;
      user.referralCode = null;
      user.isPhoneVerified = false;
      user.isAdmin = false;
      await manager.save(User, user);

      return keys;
    });

    // Best effort: the account is already gone, and an orphaned file in the
    // bucket is not worth failing the request over.
    for (const key of objectKeys) {
      try {
        await this.storage.deleteFile(key);
      } catch {
        this.logger.warn(`Could not remove ${key} after account deletion`);
      }
    }
  }

  private async requireUser(userId: string): Promise<User> {
    const user = await this.users.findOne({ where: { id: userId } });

    if (!user) {
      // Reachable with a still-valid access token for a deleted account — the
      // token is stateless and lives up to 15 minutes past deletion.
      throw new NotFoundException('Account no longer exists');
    }

    return user;
  }
}

function generateReferralCode(): string {
  const bytes = crypto.randomBytes(CODE_LENGTH);
  let code = '';

  for (let i = 0; i < CODE_LENGTH; i++) {
    code += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
  }

  return code;
}

/**
 * A phone value no real number can take (real ones are all digits), unique
 * per account and within the 15-character column. Lets the original number
 * register again while the anonymised row keeps its unique index satisfied.
 */
export function deletedPhonePlaceholder(userId: string): string {
  return `x${userId.replace(/-/g, '').slice(0, 14)}`;
}

function isUniqueViolation(error: unknown): boolean {
  return (
    error instanceof QueryFailedError &&
    (error as QueryFailedError & { code?: string }).code === PG_UNIQUE_VIOLATION
  );
}
