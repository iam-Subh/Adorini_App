import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiResponse, ApiTags } from '@nestjs/swagger';

import {
  AdminOrderDetailDto,
  AdminOrderSummaryDto,
  CancelAdminOrderDto,
  ListAdminOrdersQueryDto,
  ShipAdminOrderDto,
} from '../dto/admin-orders.dto';
import {
  AdminOrdersService,
  type AdminOrderDetail,
  type AdminOrderSummary,
} from '../services/admin-orders.service';
import { AdminGuard } from '../../../common/guards/admin.guard';
import { NoStoreInterceptor } from '../../../common/interceptors/no-store.interceptor';

@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AdminGuard)
@UseInterceptors(NoStoreInterceptor)
@Controller('admin/orders')
export class AdminOrdersController {
  constructor(private readonly adminOrders: AdminOrdersService) {}

  @Get()
  @ApiOperation({ summary: 'List all orders for staff fulfillment and support' })
  @ApiResponse({ status: 200, type: [AdminOrderSummaryDto] })
  list(@Query() query: ListAdminOrdersQueryDto): Promise<AdminOrderSummary[]> {
    return this.adminOrders.list(query.status, query.search, query.limit, query.offset);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Full order detail for staff' })
  @ApiResponse({ status: 200, type: AdminOrderDetailDto })
  getDetail(@Param('id', ParseUUIDPipe) id: string): Promise<AdminOrderDetail> {
    return this.adminOrders.getDetail(id);
  }

  @Post(':id/confirm')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Confirm an order (ORDERED or PENDING_VERIFICATION -> CONFIRMED)' })
  @ApiResponse({ status: 200, type: AdminOrderDetailDto })
  confirm(@Param('id', ParseUUIDPipe) id: string): Promise<AdminOrderDetail> {
    return this.adminOrders.confirm(id);
  }

  @Post(':id/ship')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Mark a confirmed order shipped',
    description:
      'With a waybill: records it. Without one: books the parcel through Delhivery when DELHIVERY_PICKUP_LOCATION is set, otherwise refused with WAYBILL_REQUIRED.',
  })
  @ApiResponse({ status: 200, type: AdminOrderDetailDto })
  ship(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ShipAdminOrderDto,
  ): Promise<AdminOrderDetail> {
    return this.adminOrders.ship(id, dto.waybill);
  }

  @Post(':id/deliver')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Mark a shipped order delivered by hand',
    description:
      "Fallback for when Delhivery's delivery update never arrives. Settles referral credit like the webhook does.",
  })
  @ApiResponse({ status: 200, type: AdminOrderDetailDto })
  deliver(@Param('id', ParseUUIDPipe) id: string): Promise<AdminOrderDetail> {
    return this.adminOrders.markDelivered(id);
  }

  @Post(':id/cancel')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary:
      'Cancel an order as administrator (restocks pre-dispatch orders and refunds wallet credit)',
  })
  @ApiResponse({ status: 200, type: AdminOrderDetailDto })
  cancel(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CancelAdminOrderDto,
  ): Promise<AdminOrderDetail> {
    return this.adminOrders.cancel(id, dto.reason);
  }
}
