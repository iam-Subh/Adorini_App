import { ConflictException, NotFoundException } from '@nestjs/common';

import { CheckoutService } from './checkout.service';
import { OrderStatus, PaymentMethod, PaymentStatus } from '../../../common/enums/domain.enums';
import type { Order } from '../../../database/entities/order.entity';

function makeOrder(overrides: Partial<Order> = {}): Order {
  return {
    id: 'order-1',
    orderNumber: 'ADR-0001',
    userId: 'user-1',
    status: OrderStatus.ORDERED,
    paymentMethod: PaymentMethod.UPI,
    paymentStatus: PaymentStatus.PENDING,
    cashfreeOrderId: 'ADR-0001',
    ...overrides,
  } as Order;
}

describe('CheckoutService.confirmPayment', () => {
  let ordersFindOne: jest.Mock;
  let lockedFindOne: jest.Mock;
  let reconcilePayment: jest.Mock;
  let transition: jest.Mock;
  let setPaymentStatus: jest.Mock;
  let service: CheckoutService;

  beforeEach(() => {
    ordersFindOne = jest.fn().mockResolvedValue(makeOrder());
    lockedFindOne = jest.fn().mockResolvedValue(makeOrder());
    reconcilePayment = jest.fn();
    transition = jest.fn().mockImplementation((_m: unknown, _id: string, target: OrderStatus) =>
      Promise.resolve({
        order: makeOrder({ status: target, paymentStatus: PaymentStatus.PAID }),
        changed: true,
      }),
    );
    setPaymentStatus = jest
      .fn()
      .mockImplementation((_m: unknown, _id: string, paymentStatus: PaymentStatus) =>
        Promise.resolve(makeOrder({ status: OrderStatus.CANCELLED, paymentStatus })),
      );

    const manager = { findOne: lockedFindOne };
    const dataSource = {
      transaction: jest.fn((work: (m: typeof manager) => unknown) => work(manager)),
    };
    const config = { get: jest.fn().mockReturnValue('live-app-id') };

    service = new CheckoutService(
      { findOne: ordersFindOne } as never,
      {} as never,
      {} as never,
      dataSource as never,
      {} as never,
      {} as never,
      {} as never,
      {} as never,
      {} as never,
      { reconcilePayment } as never,
      config as never,
      { transition, setPaymentStatus } as never,
    );
  });

  it('confirms the order when Cashfree says it is paid', async () => {
    reconcilePayment.mockResolvedValue({ orderId: 'ADR-0001', orderStatus: 'PAID' });

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(transition).toHaveBeenCalledWith(expect.anything(), 'order-1', OrderStatus.CONFIRMED, {
      paymentStatus: PaymentStatus.PAID,
    });
    expect(result).toEqual({
      status: OrderStatus.CONFIRMED,
      paymentStatus: PaymentStatus.PAID,
      paymentSessionId: null,
    });
  });

  it('changes nothing when the webhook already confirmed it under the lock', async () => {
    reconcilePayment.mockResolvedValue({ orderId: 'ADR-0001', orderStatus: 'PAID' });
    lockedFindOne.mockResolvedValue(
      makeOrder({ status: OrderStatus.CONFIRMED, paymentStatus: PaymentStatus.PAID }),
    );

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(transition).not.toHaveBeenCalled();
    expect(result.status).toBe(OrderStatus.CONFIRMED);
  });

  it('does not call Cashfree for an order already marked paid', async () => {
    ordersFindOne.mockResolvedValue(
      makeOrder({ status: OrderStatus.CONFIRMED, paymentStatus: PaymentStatus.PAID }),
    );

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(reconcilePayment).not.toHaveBeenCalled();
    expect(result.paymentSessionId).toBeNull();
  });

  it('returns the live session for a retry while unpaid', async () => {
    reconcilePayment.mockResolvedValue({
      orderId: 'ADR-0001',
      orderStatus: 'ACTIVE',
      paymentSessionId: 'session_abc',
    });

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(transition).not.toHaveBeenCalled();
    expect(result).toEqual({
      status: OrderStatus.ORDERED,
      paymentStatus: PaymentStatus.PENDING,
      paymentSessionId: 'session_abc',
    });
  });

  it('offers no retry once the Cashfree order has expired', async () => {
    reconcilePayment.mockResolvedValue({
      orderId: 'ADR-0001',
      orderStatus: 'EXPIRED',
      paymentSessionId: 'session_abc',
    });

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(result.paymentSessionId).toBeNull();
  });

  it('records a payment that lands on a cancelled order instead of reviving it', async () => {
    ordersFindOne.mockResolvedValue(makeOrder({ status: OrderStatus.CANCELLED }));
    lockedFindOne.mockResolvedValue(makeOrder({ status: OrderStatus.CANCELLED }));
    reconcilePayment.mockResolvedValue({ orderId: 'ADR-0001', orderStatus: 'PAID' });

    const result = await service.confirmPayment('user-1', 'order-1');

    expect(transition).not.toHaveBeenCalled();
    expect(setPaymentStatus).toHaveBeenCalledWith(expect.anything(), 'order-1', PaymentStatus.PAID);
    expect(result.status).toBe(OrderStatus.CANCELLED);
  });

  it('refuses a COD order', async () => {
    ordersFindOne.mockResolvedValue(makeOrder({ paymentMethod: PaymentMethod.COD }));

    await expect(service.confirmPayment('user-1', 'order-1')).rejects.toBeInstanceOf(
      ConflictException,
    );
  });

  it("404s for someone else's order", async () => {
    ordersFindOne.mockResolvedValue(null);

    await expect(service.confirmPayment('user-2', 'order-1')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});
