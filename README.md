<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class ProfitDistributionKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        // Single analyses revenue for brand ID 1
        $singleBrand1 = DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->whereNotNull('order_items.product_id')
            ->where('orders.brand_id', 1)
            ->sum('order_items.total');

        // Single analyses revenue for other brands
        $singleOtherBrands = DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->whereNotNull('order_items.product_id')
            ->where('orders.brand_id', '!=', 1)
            ->sum('order_items.total');

        // Packages revenue for all brands
        $packagesRevenue = DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->whereNull('order_items.product_id')
            ->sum('order_items.total');

        // Discounts for orders containing single analyses from brand ID 1
        $discountBrand1 = DB::table('orders')
            ->where('brand_id', 1)
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->sum('discount');

        // Discounts for orders containing single analyses from other brands
        $discountOtherBrands = DB::table('orders')
            ->where('brand_id', '!=', 1)
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->sum('discount');

        // Net revenue after discounts
        $singleBrand1Net = $singleBrand1 - $discountBrand1;

        $singleOtherBrandsNet = $singleOtherBrands - $discountOtherBrands;

        // Total net revenue
        $totalRevenue = $singleBrand1Net
            + $singleOtherBrandsNet
            + $packagesRevenue;

        // Profit distribution
        $driverProfit = $totalRevenue * 0.15;

        $labProfit = ($singleBrand1Net * 0.50)
            + ($singleOtherBrandsNet * 0.75)
            + ($packagesRevenue * 0.75);

        $companyProfit = ($singleBrand1Net * 0.35)
            + ($singleOtherBrandsNet * 0.10)
            + ($packagesRevenue * 0.10);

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