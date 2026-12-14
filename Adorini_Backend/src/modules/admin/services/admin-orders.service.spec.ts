import {
  BadGatewayException,
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, type TestingModule } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';

import { AdminOrdersService } from './admin-orders.service';
import { OrderStatus, PaymentMethod, PaymentStatus } from '../../../common/enums/domain.enums';
import { Order } from '../../../database/entities/order.entity';
import { OrderItem } from '../../../database/entities/order-item.entity';
import { OrderTransitionService } from '../../orders/services/order-transition.service';
import { OrdersService } from '../../orders/services/orders.service';
import { WalletCreditService } from '../../wallet/services/wallet-credit.service';
import { LogisticsService } from '../../../providers/logistics/logistics.service';

describe('AdminOrdersService', () => {
  let service: AdminOrdersService;
  let orderFindOne: jest.Mock;
  let orderItemsFind: jest.Mock;
  let txManager: {
    findOne: jest.Mock;
    update: jest.Mock;
  };
  let transition: jest.Mock;
  let performCancellation: jest.Mock;
  let createShipment: jest.Mock;
  let creditReferral: jest.Mock;
  let pickupLocation: string;

  async function build(): Promise<void> {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AdminOrdersService,
        {
          provide: getRepositoryToken(Order),
          useValue: {
            findOne: orderFindOne,
            createQueryBuilder: jest.fn(),
          },
        },
        {
          provide: getRepositoryToken(OrderItem),
          useValue: {
            find: orderItemsFind,
            createQueryBuilder: jest.fn(),
          },
        },
        { provide: OrderTransitionService, useValue: { transition } },
        { provide: OrdersService, useValue: { performCancellation } },
        {
          provide: DataSource,
          useValue: {
            transaction: jest.fn((cb: (m: typeof txManager) => Promise<unknown>) => cb(txManager)),
          },
        },
        { provide: LogisticsService, useValue: { createShipment } },
        {
          provide: WalletCreditService,
          useValue: { creditReferralForDeliveredOrder: creditReferral },
        },
        {
          provide: ConfigService,
          useValue: {
            get: jest.fn((key: string) =>
              key === 'DELHIVERY_PICKUP_LOCATION' ? pickupLocation : 500,
            ),
          },
        },
      ],
    }).compile();

    service = module.get(AdminOrdersService);
  }

  const sampleOrder = (overrides: Partial<Order> = {}): Order =>
    ({
      id: 'order-1',
      orderNumber: 'ADR-2026-0001',
      userId: 'user-1',
      user: { id: 'user-1', fullName: 'Ananya', phone: '9876543210' },
      status: OrderStatus.ORDERED,
      paymentMethod: PaymentMethod.COD,
      paymentStatus: PaymentStatus.PENDING,
      subtotalPaise: 149900,
      discountPaise: 0,
      deliveryFeePaise: 0,
      walletCreditPaise: 0,
      totalPaise: 149900,
      shippingAddress: {
        recipientName: 'Ananya',
        recipientPhone: '9876543210',
        line1: '12 Park Street',
        line2: null,
        city: 'Kolkata',
        state: 'West Bengal',
        pincode: '700016',
      },
      delhiveryWaybill: null,
      codVerifiedAt: null,
      shippedAt: null,
      deliveredAt: null,
      cancelledAt: null,
      cancellationReason: null,
      restockedAt: null,
      deliveryAttempts: 0,
      lastDeliveryFailedAt: null,
      createdAt: new Date('2026-10-01T10:00:00Z'),
      ...overrides,
    }) as unknown as Order;

  beforeEach(async () => {
    orderFindOne = jest.fn();
    orderItemsFind = jest.fn().mockResolvedValue([
      {
        id: 'item-1',
        productId: 'prod-1',
        productName: 'Ajrak Kurta',
        sku: 'AJ-42',
        nominalSize: 42,
        colour: 'Red',
        unitPricePaise: 149900,
        quantity: 1,
        lineTotalPaise: 149900,
      },
    ]);
    txManager = {
      findOne: jest.fn(),
      update: jest.fn().mockResolvedValue({}),
    };
    transition = jest.fn().mockResolvedValue({ order: sampleOrder(), changed: true });
    performCancellation = jest.fn().mockResolvedValue(undefined);

    createShipment = jest.fn().mockResolvedValue({ packages: [{ waybill: 'AUTO123' }] });
    creditReferral = jest.fn().mockResolvedValue({ outcome: 'none' });
    pickupLocation = '';
    await build();
  });

  it('throws NotFoundException when order detail is missing', async () => {
    orderFindOne.mockResolvedValue(null);
    await expect(service.getDetail('missing')).rejects.toThrow(NotFoundException);
  });

  it('confirms a PENDING_VERIFICATION order and stamps codVerifiedAt', async () => {
    const pendingOrder = sampleOrder({ status: OrderStatus.PENDING_VERIFICATION });
    txManager.findOne.mockResolvedValue(pendingOrder);
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CONFIRMED }));

    const result = await service.confirm('order-1');

    expect(txManager.update).toHaveBeenCalledWith(
      Order,
      'order-1',
      expect.objectContaining({ codVerifiedAt: expect.any(Date) }),
    );
    expect(transition).toHaveBeenCalledWith(txManager, 'order-1', OrderStatus.CONFIRMED);
    expect(result.status).toBe(OrderStatus.CONFIRMED);
  });

  it('ships a CONFIRMED order with a trimmed Delhivery waybill', async () => {
    orderFindOne
      .mockResolvedValueOnce(sampleOrder({ status: OrderStatus.CONFIRMED }))
      .mockResolvedValue(
        sampleOrder({ status: OrderStatus.SHIPPED, delhiveryWaybill: 'WB123456' }),
      );

    const result = await service.ship('order-1', '  WB123456  ');

    expect(transition).toHaveBeenCalledWith(txManager, 'order-1', OrderStatus.SHIPPED, {
      delhiveryWaybill: 'WB123456',
    });
    expect(result.delhiveryWaybill).toBe('WB123456');
  });

  it('restocks immediately when admin cancels a pre-dispatch order', async () => {
    const confirmed = sampleOrder({ status: OrderStatus.CONFIRMED });
    txManager.findOne.mockResolvedValue(confirmed);
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CANCELLED }));

    await service.cancel('order-1', 'Out of stock');

    expect(performCancellation).toHaveBeenCalledWith(txManager, confirmed, 'Out of stock', {
      restockNow: true,
    });
  });

  it('defers restock when admin cancels an already-shipped order', async () => {
    const shipped = sampleOrder({ status: OrderStatus.SHIPPED });
    txManager.findOne.mockResolvedValue(shipped);
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CANCELLED }));

    await service.cancel('order-1', 'Courier RTO');

    expect(performCancellation).toHaveBeenCalledWith(txManager, shipped, 'Courier RTO', {
      restockNow: false,
    });
  });

  it('rejects cancelling a terminal DELIVERED order', async () => {
    txManager.findOne.mockResolvedValue(sampleOrder({ status: OrderStatus.DELIVERED }));

    await expect(service.cancel('order-1')).rejects.toThrow(ConflictException);
    expect(performCancellation).not.toHaveBeenCalled();
  });

  it('refuses to confirm an online order that has not been paid', async () => {
    txManager.findOne.mockResolvedValue(
      sampleOrder({ paymentMethod: PaymentMethod.UPI, paymentStatus: PaymentStatus.PENDING }),
    );

    await expect(service.confirm('order-1')).rejects.toThrow(ConflictException);
    expect(transition).not.toHaveBeenCalled();
  });

  it('requires a waybill when automatic Delhivery booking is not configured', async () => {
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CONFIRMED }));

    await expect(service.ship('order-1')).rejects.toThrow(BadRequestException);
    expect(createShipment).not.toHaveBeenCalled();
    expect(transition).not.toHaveBeenCalled();
  });

  it('books with Delhivery and saves the returned waybill when configured', async () => {
    pickupLocation = 'Adorini Kolkata';
    await build();
    orderFindOne
      .mockResolvedValueOnce(sampleOrder({ status: OrderStatus.CONFIRMED }))
      .mockResolvedValue(sampleOrder({ status: OrderStatus.SHIPPED, delhiveryWaybill: 'AUTO123' }));

    await service.ship('order-1');

    const payload = (
      createShipment.mock.calls as [
        { shipments: Record<string, unknown>[]; pickup_location: { name: string } },
      ][]
    )[0][0];
    expect(payload.pickup_location.name).toBe('Adorini Kolkata');
    expect(payload.shipments[0]).toEqual(
      expect.objectContaining({
        order: 'ADR-2026-0001',
        payment_mode: 'COD',
        cod_amount: 1499,
        phone: '9876543210',
        pin: '700016',
      }),
    );
    expect(transition).toHaveBeenCalledWith(txManager, 'order-1', OrderStatus.SHIPPED, {
      delhiveryWaybill: 'AUTO123',
    });
  });

  it('leaves the order unshipped when Delhivery rejects the booking', async () => {
    pickupLocation = 'Adorini Kolkata';
    await build();
    createShipment.mockRejectedValue(new Error('Pincode not serviceable'));
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CONFIRMED }));

    await expect(service.ship('order-1')).rejects.toThrow(BadGatewayException);
    expect(transition).not.toHaveBeenCalled();
  });

  it('refuses to ship an order that is not confirmed', async () => {
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.ORDERED }));

    await expect(service.ship('order-1', 'WB1')).rejects.toThrow(ConflictException);
  });

  it('marks a shipped COD order delivered, paid, and settles referral credit', async () => {
    txManager.findOne.mockResolvedValue(sampleOrder({ status: OrderStatus.SHIPPED }));
    orderFindOne.mockResolvedValue(sampleOrder({ status: OrderStatus.DELIVERED }));

    await service.markDelivered('order-1');

    expect(transition).toHaveBeenCalledWith(txManager, 'order-1', OrderStatus.DELIVERED, {
      paymentStatus: PaymentStatus.PAID,
    });
    expect(creditReferral).toHaveBeenCalledWith(txManager, 'order-1');
  });

  it('refuses to mark an unshipped order delivered', async () => {
    txManager.findOne.mockResolvedValue(sampleOrder({ status: OrderStatus.CONFIRMED }));

    await expect(service.markDelivered('order-1')).rejects.toThrow(ConflictException);
    expect(transition).not.toHaveBeenCalled();
  });
});
