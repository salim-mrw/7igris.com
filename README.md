<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class PackagesKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        $totalPackages = DB::table('packages')->count();

        $activePackages = DB::table('packages')
            ->where('status', 1)
            ->count();

        $inactivePackages = DB::table('packages')
            ->where('status', 0)
            ->count();

        return [
            Stat::make('Total Packages', number_format($totalPackages))
                ->description('All packages')
                ->icon('heroicon-o-cube')
                ->color('primary'),

            Stat::make('Active Packages', number_format($activePackages))
                ->description('Currently active packages')
                ->icon('heroicon-o-check-circle')
                ->color('success'),

            Stat::make('Inactive Packages', number_format($inactivePackages))
                ->description('Currently inactive packages')
                ->icon('heroicon-o-x-circle')
                ->color('danger'),
        ];
    }
}