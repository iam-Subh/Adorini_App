import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import { AdminCatalogController } from './controllers/admin-catalog.controller';
import { AdminOrdersController } from './controllers/admin-orders.controller';
import { AdminCatalogService } from './services/admin-catalog.service';
import { AdminOrdersService } from './services/admin-orders.service';
import { SearchAnalyticsService } from './services/search-analytics.service';
import { Brand } from '../../database/entities/brand.entity';
import { Category } from '../../database/entities/category.entity';
import { MediaAsset } from '../../database/entities/media-asset.entity';
import { Order } from '../../database/entities/order.entity';
import { OrderItem } from '../../database/entities/order-item.entity';
import { Product } from '../../database/entities/product.entity';
import { ProductVariant } from '../../database/entities/product-variant.entity';
import { SearchQuery } from '../../database/entities/search-query.entity';
import { SizeEnquiry } from '../../database/entities/size-enquiry.entity';
import { User } from '../../database/entities/user.entity';
import { OrdersModule } from '../orders/orders.module';
import { WalletModule } from '../wallet/wallet.module';
import { LogisticsModule } from '../../providers/logistics/logistics.module';
import { StorageModule } from '../../providers/storage/storage.module';

/**
 * `User` is registered here because `AdminGuard` reads `is_admin` from it on
 * every request rather than trusting a token claim.
 */
@Module({
  imports: [
    TypeOrmModule.forFeature([
      Product,
      ProductVariant,
      Category,
      Brand,
      SizeEnquiry,
      SearchQuery,
      User,
      MediaAsset,
      Order,
      OrderItem,
    ]),
    OrdersModule,
    StorageModule,
    // Booking parcels on "ship", and settling referral credit on a manual
    // "delivered" the same way the Delhivery webhook does.
    LogisticsModule,
    WalletModule,
  ],
  controllers: [AdminCatalogController, AdminOrdersController],
  providers: [AdminCatalogService, AdminOrdersService, SearchAnalyticsService],
  exports: [AdminCatalogService, AdminOrdersService],
})
export class AdminModule {}
