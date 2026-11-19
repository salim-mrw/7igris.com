<?php

namespace App\Filament\Widgets;

use App\Models\Order;
use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class CashInflowChart extends ChartWidget
{
    protected ?string $heading = 'Cash Inflow';

    protected function getData(): array
    {
        $orders = Order::query()
            ->selectRaw('MONTH(created_at) as month')
            ->selectRaw('SUM(total_price) as total')
            ->whereYear('created_at', now()->year)
            ->groupBy(DB::raw('MONTH(created_at)'))
            ->orderBy('month')
            ->pluck('total', 'month');

        return [
            'datasets' => [
                [
                    'label' => 'Cash Inflow',
                    'data' => collect(range(1, 12))
                        ->map(fn ($month) => (float) ($orders[$month] ?? 0))
                        ->toArray(),
                ],
            ],
            'labels' => [
                'Jan', 'Feb', 'Mar', 'Apr',
                'May', 'Jun', 'Jul', 'Aug',
                'Sep', 'Oct', 'Nov', 'Dec',
            ],
        ];
    }

    protected function getType(): string
    {
        return 'line';
    }
}