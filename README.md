<?php

namespace App\Filament\Widgets;

use App\Models\Order;
use App\Models\OrderItem;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class SingleDiscountKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        $discount = Order::whereHas('items', function ($query) {
            $query->whereNotNull('product_id');
        })->sum('discount');

        $revenue = OrderItem::whereNotNull('product_id')->sum('total');

        $rate = ($revenue + $discount) > 0
            ? ($discount / ($revenue + $discount)) * 100
            : 0;

        return [
            Stat::make('إجمالي الخصومات', number_format($discount) . ' د.ع'),

            Stat::make('معدل الخصم', number_format($rate, 2) . '%'),
        ];
    }
}