import { createZodDto } from 'nestjs-zod';
import { z } from 'zod';

import { OrderStatus, PaymentMethod, PaymentStatus } from '../../../common/enums/domain.enums';
import { orderLineSchema, shippingAddressSchema } from '../../orders/dto/orders.dto';

export const listAdminOrdersQuerySchema = z.object({
  status: z.enum(OrderStatus).optional(),
  search: z.string().trim().max(100).optional(),
  limit: z.coerce.number().int().min(1).max(100).optional().default(50),
  offset: z.coerce.number().int().nonnegative().optional().default(0),
});

export const shipAdminOrderSchema = z.object({
  waybill: z.string().trim().min(1).max(64).optional(),
});

export const cancelAdminOrderSchema = z.object({
  reason: z.string().trim().max(255).optional(),
});

export class ListAdminOrdersQueryDto extends createZodDto(listAdminOrdersQuerySchema) {}
export class ShipAdminOrderDto extends createZodDto(shipAdminOrderSchema) {}
export class CancelAdminOrderDto extends createZodDto(cancelAdminOrderSchema) {}

const isoTimestamp = z.iso.datetime();

export const adminOrderSummarySchema = z.object({
  id: z.uuid(),
  orderNumber: z.string(),
  userId: z.uuid(),
  customerName: z.string().nullable(),
  customerPhone: z.string().nullable(),
  status: z.enum(OrderStatus),
  paymentMethod: z.enum(PaymentMethod),
  paymentStatus: z.enum(PaymentStatus),
  totalPaise: z.number().int(),
  itemCount: z.number().int(),
  delhiveryWaybill: z.string().nullable(),
  createdAt: isoTimestamp,
});

export const adminOrderDetailSchema = adminOrderSummarySchema.extend({
  subtotalPaise: z.number().int(),
  discountPaise: z.number().int(),
  deliveryFeePaise: z.number().int(),
  walletCreditPaise: z.number().int(),
  shippingAddress: shippingAddressSchema,
  codVerifiedAt: isoTimestamp.nullable(),
  shippedAt: isoTimestamp.nullable(),
  deliveredAt: isoTimestamp.nullable(),
  cancelledAt: isoTimestamp.nullable(),
  cancellationReason: z.string().nullable(),
  restockedAt: isoTimestamp.nullable(),
  deliveryAttempts: z.number().int(),
  lastDeliveryFailedAt: isoTimestamp.nullable(),
  canConfirm: z.boolean(),
  canShip: z.boolean(),
  canCancel: z.boolean(),
  canMarkDelivered: z.boolean(),
  autoShipping: z.boolean(),
  items: z.array(orderLineSchema),
});

export class AdminOrderSummaryDto extends createZodDto(adminOrderSummarySchema) {}
export class AdminOrderDetailDto extends createZodDto(adminOrderDetailSchema) {}
