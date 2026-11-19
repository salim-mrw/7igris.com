<?php

namespace App\Filament\Widgets;

use App\Models\Product;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class DashboardKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        return [
            Stat::make('Total Products', Product::count())
                ->description('Total registered products')
                ->color('primary'),

            Stat::make('Active Products', Product::where('status', 1)->count())
                ->description('Currently active products')
                ->color('success'),

            Stat::make('Inactive Products', Product::where('status', 0)->count())
                ->description('Currently inactive products')
                ->color('danger'),
        ];
    }
}