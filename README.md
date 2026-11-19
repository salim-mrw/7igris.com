<?php

namespace App\Filament\Widgets;

use App\Models\User;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class UsersKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        $totalUsers = User::count();

        $totalNurses = User::where('role', 'driver')->count();

        $totalLabs = User::where('role', 'lab')->count();

        return [
            Stat::make('Total Users', number_format($totalUsers))
                ->description('All registered users')
                ->icon('heroicon-o-users'),

            Stat::make('Total Nurses', number_format($totalNurses))
                ->description('Users with driver role')
                ->icon('heroicon-o-user'),

            Stat::make('Total Laboratories', number_format($totalLabs))
                ->description('Users with lab role')
                ->icon('heroicon-o-beaker'),
        ];
    }
}