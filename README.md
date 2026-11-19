<?php

namespace App\Filament\Widgets;

use App\Models\Order;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;
use Illuminate\Support\Facades\DB;

class OrdersKpis extends StatsOverviewWidget
{
    protected function getStats(): array
    {
        $totalOrders = Order::count();

        $customers = DB::table('orders')
            ->select('phone_number')
            ->selectRaw('COUNT(*) as orders_count')
            ->whereNotNull('phone_number')
            ->where('phone_number', '!=', '')
            ->groupBy('phone_number')
            ->get();

        $totalCustomers = $customers->count();

        // Customers with more than one order
        $repeatCustomers = $customers
            ->where('orders_count', '>', 1)
            ->count();

        // Orders beyond each customer's first order
        $repeatOrders = $customers->sum(
            fn ($customer) => max(0, $customer->orders_count - 1)
        );

        $repeatCustomerRate = $totalCustomers > 0
            ? ($repeatCustomers / $totalCustomers) * 100
            : 0;

        $repeatOrderRate = $totalOrders > 0
            ? ($repeatOrders / $totalOrders) * 100
            : 0;

        return [
            Stat::make('Total Orders', number_format($totalOrders))
                ->description('All orders')
                ->icon('heroicon-o-shopping-bag'),

            Stat::make(
                'Repeat Customer Rate',
                number_format($repeatCustomerRate, 2) . '%'
            )
                ->description("$repeatCustomers repeat customers out of $totalCustomers")
                ->icon('heroicon-o-users'),

            Stat::make(
                'Repeat Order Rate',
                number_format($repeatOrderRate, 2) . '%'
            )
                ->description("$repeatOrders repeat orders")
                ->icon('heroicon-o-arrow-path'),
        ];
    }
}