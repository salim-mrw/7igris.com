<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class RepeatOrdersChart extends ChartWidget
{
    protected ?string $heading = 'Monthly Repeat Orders';

    protected function getData(): array
    {
        $orders = DB::table('orders as o')
            ->selectRaw('MONTH(o.created_at) as month')
            ->selectRaw('COUNT(*) as total')
            ->whereYear('o.created_at', now()->year)
            ->whereNotNull('o.phone_number')
            ->where('o.phone_number', '!=', '')
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('orders as previous')
                    ->whereColumn(
                        'previous.phone_number',
                        'o.phone_number'
                    )
                    ->where(function ($query) {
                        $query->whereColumn(
                            'previous.created_at',
                            '<',
                            'o.created_at'
                        )->orWhere(function ($query) {
                            $query->whereColumn(
                                'previous.created_at',
                                '=',
                                'o.created_at'
                            )->whereColumn(
                                'previous.id',
                                '<',
                                'o.id'
                            );
                        });
                    });
            })
            ->groupByRaw('MONTH(o.created_at)')
            ->pluck('total', 'month');

        return [
            'datasets' => [
                [
                    'label' => 'Repeat Orders',
                    'data' => collect(range(1, 12))
                        ->map(fn ($month) => (int) ($orders[$month] ?? 0))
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
        return 'bar';
    }
}