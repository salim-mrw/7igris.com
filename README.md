<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class ProfitDistributionKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        // Total revenue from all orders
        $totalRevenue = DB::table('orders')->sum('total');

        // Single analyses revenue for brand ID 1
        $singleAnalysesRevenue = DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->where('orders.brand_id', 1)
            ->whereNotNull('order_items.product_id')
            ->sum('order_items.total');

        // Discounts applied to single analyses for brand ID 1
        $singleAnalysesDiscount = DB::table('orders')
            ->where('brand_id', 1)
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->sum('discount');

        // Net single analyses revenue for brand ID 1
        $singleAnalysesNet = $singleAnalysesRevenue - $singleAnalysesDiscount;

        // All remaining revenue is treated as packages / other laboratories
        $otherRevenue = $totalRevenue - $singleAnalysesNet;

        // Profit distribution
        $driverProfit = ($singleAnalysesNet * 0.15)
            + ($otherRevenue * 0.15);

        $labProfit = ($singleAnalysesNet * 0.50)
            + ($otherRevenue * 0.75);

        $companyProfit = ($singleAnalysesNet * 0.35)
            + ($otherRevenue * 0.10);

        // Profit margins
        $labMargin = $totalRevenue > 0
            ? ($labProfit / $totalRevenue) * 100
            : 0;

        $companyMargin = $totalRevenue > 0
            ? ($companyProfit / $totalRevenue) * 100
            : 0;

        return [
            Stat::make(
                'Driver Profit',
                number_format($driverProfit) . ' IQD'
            ),

            Stat::make(
                'Laboratory Profit',
                number_format($labProfit) . ' IQD'
            ),

            Stat::make(
                'Company Profit',
                number_format($companyProfit) . ' IQD'
            ),

            Stat::make(
                'Laboratory Profit Margin',
                number_format($labMargin, 2) . '%'
            ),

            Stat::make(
                'Company Profit Margin',
                number_format($companyMargin, 2) . '%'
            ),
        ];
    }
}