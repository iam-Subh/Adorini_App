import {
  BadGatewayException,
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';

import { OrderStatus, PaymentMethod, PaymentStatus } from '../../../common/enums/domain.enums';
import { Order, type ShippingAddressSnapshot } from '../../../database/entities/order.entity';
import { OrderItem } from '../../../database/entities/order-item.entity';
import { canTransition } from '../../orders/services/order-state-machine';
import { OrderTransitionService } from '../../orders/services/order-transition.service';
import { OrdersService, type OrderLine } from '../../orders/services/orders.service';
import { WalletCreditService } from '../../wallet/services/wallet-credit.service';
import {
  LogisticsProviderError,
  LogisticsService,
} from '../../../providers/logistics/logistics.service';
import type { Env } from '../../../config/env.validation';

export interface AdminOrderSummary {
  id: string;
  orderNumber: string;
  userId: string;
  customerName: string | null;
  customerPhone: string | null;
  status: OrderStatus;
  paymentMethod: PaymentMethod;
  paymentStatus: PaymentStatus;
  totalPaise: number;
  itemCount: number;
  delhiveryWaybill: string | null;
  createdAt: string;
}

export interface AdminOrderDetail extends AdminOrderSummary {
  subtotalPaise: number;
  discountPaise: number;
  deliveryFeePaise: number;
  walletCreditPaise: number;
  shippingAddress: ShippingAddressSnapshot;
  codVerifiedAt: string | null;
  shippedAt: string | null;
  deliveredAt: string | null;
  cancelledAt: string | null;
  cancellationReason: string | null;
  restockedAt: string | null;
  deliveryAttempts: number;
  lastDeliveryFailedAt: string | null;
  canConfirm: boolean;
  canShip: boolean;
  canCancel: boolean;
  canMarkDelivered: boolean;
  /** True when "ship" books with Delhivery itself, so a waybill is optional. */
  autoShipping: boolean;
  items: OrderLine[];
}

const PRE_DISPATCH_STATUSES: readonly OrderStatus[] = [
  OrderStatus.ORDERED,
  OrderStatus.PENDING_VERIFICATION,
  OrderStatus.CONFIRMED,
];

@Injectable()
export class AdminOrdersService {
  private readonly logger = new Logger(AdminOrdersService.name);
  private readonly pickupLocation: string;
  private readonly parcelWeightGrams: number;

  constructor(
    @InjectRepository(Order) private readonly orders: Repository<Order>,
    @InjectRepository(OrderItem) private readonly orderItems: Repository<OrderItem>,
    private readonly transitions: OrderTransitionService,
    private readonly ordersService: OrdersService,
    private readonly dataSource: DataSource,
    private readonly logistics: LogisticsService,
    private readonly walletCredit: WalletCreditService,
    config: ConfigService<Env, true>,
  ) {
    this.pickupLocation = config.get('DELHIVERY_PICKUP_LOCATION', { infer: true }) ?? '';
    this.parcelWeightGrams = config.get('DELHIVERY_DEFAULT_WEIGHT_GRAMS', { infer: true }) ?? 500;
  }

  /** Whether "ship" can book the parcel with Delhivery by itself. */
  get autoBookingEnabled(): boolean {
    return this.pickupLocation.length > 0;
  }

  async list(
    status: OrderStatus | undefined,
    search: string | undefined,
    limit: number,
    offset: number,
  ): Promise<AdminOrderSummary[]> {
    const qb = this.orders
      .createQueryBuilder('ord')
      .leftJoinAndSelect('ord.user', 'usr')
      .orderBy('ord.createdAt', 'DESC')
      .take(limit)
      .skip(offset);

    if (status) {
      qb.andWhere('ord.status = :status', { status });
    }

    if (search) {
      const pattern = `%${search.toLowerCase()}%`;
      qb.andWhere(
        `(LOWER(ord.order_number) LIKE :pattern OR LOWER(COALESCE(usr.full_name, '')) LIKE :pattern OR COALESCE(usr.phone, '') LIKE :pattern)`,
        { pattern },
      );
    }

    const rows = await qb.getMany();
    if (rows.length === 0) {
      return [];
    }

    const counts = await this.orderItems
      .createQueryBuilder('item')
      .select('item.order_id', 'orderId')
      .addSelect('COALESCE(SUM(item.quantity), 0)', 'total')
      .where('item.order_id IN (:...ids)', { ids: rows.map((r) => r.id) })
      .groupBy('item.order_id')
      .getRawMany<{ orderId: string; total: string }>();

    const countByOrder = new Map(counts.map((c) => [c.orderId, Number(c.total)]));

    return rows.map((order) => this.toSummary(order, countByOrder.get(order.id) ?? 0));
  }

  async getDetail(orderId: string): Promise<AdminOrderDetail> {
    const order = await this.orders.findOne({
      where: { id: orderId },
      relations: { user: true },
    });

    if (!order) {
      throw new NotFoundException('Order not found');
    }

    const items = await this.orderItems.find({
      where: { orderId: order.id },
      order: { createdAt: 'ASC' },
    });

    const itemCount = items.reduce((sum, item) => sum + item.quantity, 0);

    return {
      ...this.toSummary(order, itemCount),
      subtotalPaise: order.subtotalPaise,
      discountPaise: order.discountPaise,
      deliveryFeePaise: order.deliveryFeePaise,
      walletCreditPaise: order.walletCreditPaise,
      shippingAddress: order.shippingAddress,
      codVerifiedAt: order.codVerifiedAt?.toISOString() ?? null,
      shippedAt: order.shippedAt?.toISOString() ?? null,
      deliveredAt: order.deliveredAt?.toISOString() ?? null,
      cancelledAt: order.cancelledAt?.toISOString() ?? null,
      cancellationReason: order.cancellationReason,
      restockedAt: order.restockedAt?.toISOString() ?? null,
      deliveryAttempts: order.deliveryAttempts,
      lastDeliveryFailedAt: order.lastDeliveryFailedAt?.toISOString() ?? null,
      // An unpaid online order confirms itself when paid — never by hand.
      canConfirm:
        canTransition(order.status, OrderStatus.CONFIRMED) &&
        (order.paymentMethod === PaymentMethod.COD || order.paymentStatus === PaymentStatus.PAID),
      canShip: order.status === OrderStatus.CONFIRMED,
      canCancel: canTransition(order.status, OrderStatus.CANCELLED),
      canMarkDelivered: canTransition(order.status, OrderStatus.DELIVERED),
      autoShipping: this.autoBookingEnabled,
      items: items.map((item) => ({
        id: item.id,
        productId: item.productId,
        productName: item.productName,
        sku: item.sku,
        nominalSize: item.nominalSize,
        colour: item.colour,
        unitPricePaise: item.unitPricePaise,
        quantity: item.quantity,
        lineTotalPaise: item.lineTotalPaise,
      })),
    };
  }

  async confirm(orderId: string): Promise<AdminOrderDetail> {
    await this.dataSource.transaction(async (manager) => {
      const order = await manager.findOne(Order, {
        where: { id: orderId },
        lock: { mode: 'pessimistic_write' },
      });

      if (!order) {
        throw new NotFoundException('Order not found');
      }

      // An online order is confirmed by its payment, never by hand: confirming
      // an unpaid one would ship goods nobody has paid for.
      if (order.paymentMethod !== PaymentMethod.COD && order.paymentStatus !== PaymentStatus.PAID) {
        throw new ConflictException({
          code: 'PAYMENT_NOT_RECEIVED',
          message:
            'This order is paid online and the payment has not been received. It confirms by itself once paid.',
        });
      }

      if (order.status === OrderStatus.PENDING_VERIFICATION && !order.codVerifiedAt) {
        await manager.update(Order, order.id, { codVerifiedAt: new Date() });
      }

      await this.transitions.transition(manager, order.id, OrderStatus.CONFIRMED);
    });

    return this.getDetail(orderId);
  }

  /**
   * Marks a CONFIRMED order shipped.
   *
   * With a waybill, records it (parcel booked in Delhivery by hand). Without
   * one, books the parcel through the Delhivery API when a pickup location is
   * configured, and refuses otherwise — an order shipped with no waybill can
   * never be matched by Delhivery's tracking webhook, so it would never reach
   * DELIVERED and its return window and referral payout would never open.
   */
  async ship(orderId: string, waybill?: string): Promise<AdminOrderDetail> {
    const order = await this.orders.findOne({ where: { id: orderId } });

    if (!order) {
      throw new NotFoundException('Order not found');
    }

    if (order.status !== OrderStatus.CONFIRMED) {
      throw new ConflictException({
        code: 'ORDER_NOT_CONFIRMED',
        message: `Only confirmed orders can be shipped; this one is ${order.status}.`,
      });
    }

    let finalWaybill = waybill?.trim() || null;

    if (!finalWaybill) {
      if (!this.autoBookingEnabled) {
        throw new BadRequestException({
          code: 'WAYBILL_REQUIRED',
          message:
            'Automatic Delhivery booking is not set up. Book the parcel in Delhivery, then enter its waybill number.',
        });
      }
      finalWaybill = await this.bookShipment(order);
    }

    const waybillToSave = finalWaybill;
    await this.dataSource.transaction(async (manager) => {
      await this.transitions.transition(manager, order.id, OrderStatus.SHIPPED, {
        delhiveryWaybill: waybillToSave,
      });
    });

    return this.getDetail(orderId);
  }

  /**
   * Manual fallback for when Delhivery's "delivered" webhook never arrives
   * (parcel shipped outside Delhivery, or a lost callback). Does what that
   * webhook does: moves the order to DELIVERED and settles any referral
   * credit, in one transaction.
   */
  async markDelivered(orderId: string): Promise<AdminOrderDetail> {
    await this.dataSource.transaction(async (manager) => {
      const order = await manager.findOne(Order, {
        where: { id: orderId },
        lock: { mode: 'pessimistic_write' },
      });

      if (!order) {
        throw new NotFoundException('Order not found');
      }

      if (
        !canTransition(order.status, OrderStatus.DELIVERED) &&
        order.status !== OrderStatus.DELIVERED
      ) {
        throw new ConflictException({
          code: 'ORDER_NOT_SHIPPED',
          message: `Only shipped orders can be marked delivered; this one is ${order.status}.`,
        });
      }

      const { changed } = await this.transitions.transition(
        manager,
        order.id,
        OrderStatus.DELIVERED,
        // COD is collected at the door, so delivery is when it is paid.
        order.paymentMethod === PaymentMethod.COD ? { paymentStatus: PaymentStatus.PAID } : {},
      );

      if (changed) {
        const credit = await this.walletCredit.creditReferralForDeliveredOrder(manager, order.id);
        this.logger.log(`Referral settlement for order ${order.orderNumber}: ${credit.outcome}`);
      }
    });

    return this.getDetail(orderId);
  }

  private async bookShipment(order: Order): Promise<string> {
    const items = await this.orderItems.find({ where: { orderId: order.id } });
    const address = order.shippingAddress;
    const isCod = order.paymentMethod === PaymentMethod.COD;
    const rupees = (paise: number): number => Number((paise / 100).toFixed(2));
    const quantity = items.reduce((sum, item) => sum + item.quantity, 0);

    try {
      const response = await this.logistics.createShipment({
        shipments: [
          {
            name: address.recipientName,
            add: [address.line1, address.line2].filter(Boolean).join(', '),
            pin: address.pincode,
            city: address.city,
            state: address.state,
            country: 'India',
            // Delhivery wants the bare 10-digit mobile number.
            phone: address.recipientPhone.replace(/\D/g, '').slice(-10),
            order: order.orderNumber,
            payment_mode: isCod ? 'COD' : 'Pre-paid',
            cod_amount: isCod ? rupees(order.totalPaise) : 0,
            total_amount: rupees(order.totalPaise),
            products_desc: items
              .map((item) => `${item.productName} (${item.nominalSize}) x${item.quantity}`)
              .join(', ')
              .slice(0, 250),
            quantity: String(quantity || 1),
            weight: this.parcelWeightGrams,
          },
        ],
        pickup_location: { name: this.pickupLocation },
      });

      const waybill = response.packages?.find((pkg) => pkg.waybill)?.waybill;
      if (!waybill) {
        throw new LogisticsProviderError('Delhivery accepted the booking but returned no waybill');
      }

      this.logger.log(`Booked Delhivery shipment ${waybill} for order ${order.orderNumber}`);
      return waybill;
    } catch (error) {
      const reason = error instanceof Error ? error.message : String(error);
      this.logger.error(`Delhivery booking failed for order ${order.orderNumber}: ${reason}`);
      throw new BadGatewayException({
        code: 'DELHIVERY_BOOKING_FAILED',
        message: `Delhivery could not book this parcel: ${reason}. You can book it in Delhivery and enter the waybill instead.`,
      });
    }
  }

  async cancel(orderId: string, reason?: string): Promise<AdminOrderDetail> {
    await this.dataSource.transaction(async (manager) => {
      const order = await manager.findOne(Order, {
        where: { id: orderId },
        lock: { mode: 'pessimistic_write' },
      });

      if (!order) {
        throw new NotFoundException('Order not found');
      }

      if (!canTransition(order.status, OrderStatus.CANCELLED)) {
        throw new ConflictException(
          `Order ${order.id} cannot move from ${order.status} to CANCELLED`,
        );
      }

      const restockNow = PRE_DISPATCH_STATUSES.includes(order.status);
      await this.ordersService.performCancellation(
        manager,
        order,
        reason?.trim() || 'Cancelled by administrator',
        { restockNow },
      );
    });

    return this.getDetail(orderId);
  }

  private toSummary(order: Order, itemCount: number): AdminOrderSummary {
    return {
      id: order.id,
      orderNumber: order.orderNumber,
      userId: order.userId,
      customerName: order.user?.fullName ?? order.shippingAddress?.recipientName ?? null,
      customerPhone: order.user?.phone ?? order.shippingAddress?.recipientPhone ?? null,
      status: order.status,
      paymentMethod: order.paymentMethod,
      paymentStatus: order.paymentStatus,
      totalPaise: order.totalPaise,
      itemCount,
      delhiveryWaybill: order.delhiveryWaybill,
      createdAt: order.createdAt.toISOString(),
    };
  }
}
