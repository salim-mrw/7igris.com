<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class ProfitDistributionKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        // عائد التحاليل المفردة قبل الخصم
        $singleRevenue = DB::table('order_items')
            ->whereNotNull('product_id')
            ->sum('total');

        // إجمالي خصومات الطلبات التي تحتوي تحاليل مفردة
        $singleDiscount = DB::table('orders')
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->sum('discount');

        // عائد التحاليل المفردة بعد الخصم
        $singleNet = $singleRevenue - $singleDiscount;

        // عائد البكجات
        $totalRevenue = DB::table('orders')->sum('total');
        $packagesRevenue = $totalRevenue - $singleNet;

        // حصة المندوب
        $driverProfit = ($singleNet * 0.15) + ($packagesRevenue * 0.15);

        // حصة المختبر
        $labProfit = ($singleNet * 0.50) + ($packagesRevenue * 0.75);

        // حصة الشركة
        $companyProfit = ($singleNet * 0.35) + ($packagesRevenue * 0.10);

        // هامش ربح المختبر والشركة من إجمالي الإيرادات
        $labMargin = $totalRevenue > 0
            ? ($labProfit / $totalRevenue) * 100
            : 0;

        $companyMargin = $totalRevenue > 0
            ? ($companyProfit / $totalRevenue) * 100
            : 0;

        return [
            Stat::make('أرباح المندوب', number_format($driverProfit) . ' د.ع'),

            Stat::make('أرباح المختبر', number_format($labProfit) . ' د.ع'),

            Stat::make('أرباح الشركة', number_format($companyProfit) . ' د.ع'),

            Stat::make('هامش ربح المختبر', number_format($labMargin, 2) . '%'),

            Stat::make('هامش ربح الشركة', number_format($companyMargin, 2) . '%'),
        ];
    }
}