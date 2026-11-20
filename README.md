<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class SingleDiscountKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        // إجمالي خصومات التحاليل المفردة
        $discount = DB::table('orders')
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->sum('discount');

        // إجمالي عائد التحاليل المفردة
        $revenue = DB::table('order_items')
            ->whereNotNull('product_id')
            ->sum('total');

        // معدل الخصم
        $rate = ($revenue + $discount) > 0
            ? ($discount / ($revenue + $discount)) * 100
            : 0;

        return [
            Stat::make('إجمالي خصومات التحاليل المفردة', number_format($discount) . ' د.ع'),

            Stat::make('معدل الخصم على التحاليل المفردة', number_format($rate, 2) . '%'),
        ];
    }
}