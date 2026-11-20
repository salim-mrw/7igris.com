<?php

namespace App\Filament\Widgets;

use App\Models\Order;
use App\Models\OrderItem;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class RevenueStatsOverview extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        // العائد الكلي
        $totalRevenue = Order::sum('total');

        // عائد التحاليل المفردة
        $singleProductsRevenue = OrderItem::whereNotNull('product_id')
            ->sum('total');

        // عائد البكجات
        $packagesRevenue = $totalRevenue - $singleProductsRevenue;

        return [

            Stat::make(
                'العائد الكلي',
                number_format($totalRevenue) . ' د.ع'
            )
                ->description('إجمالي عائد الطلبات')
                ->descriptionIcon('heroicon-m-banknotes')
                ->color('success'),

            Stat::make(
                'عائد التحاليل المفردة',
                number_format($singleProductsRevenue) . ' د.ع'
            )
                ->description('الطلبات التي تحتوي على product_id')
                ->descriptionIcon('heroicon-m-beaker')
                ->color('info'),

            Stat::make(
                'عائد البكجات',
                number_format($packagesRevenue) . ' د.ع'
            )
                ->description('العائد الكلي ناقص عائد التحاليل المفردة')
                ->descriptionIcon('heroicon-m-archive-box')
                ->color('warning'),

        ];
    }
}