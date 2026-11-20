<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class BrandOneOrdersChart extends ChartWidget
{
    protected ?string $heading = 'Brand 1 Orders vs Other Labs';

    protected function getData(): array
    {
        $brandOne = DB::table('orders')
            ->where('brand_id', 1)
            ->count();

        $otherLabs = DB::table('orders')
            ->whereNotNull('brand_id')
            ->where('brand_id', '!=', 1)
            ->count();

        return [
            'datasets' => [
                [
                    'data' => [$brandOne, $otherLabs],
                ],
            ],
            'labels' => [
                'Brand 1',
                'Other Laboratories',
            ],
        ];
    }

    protected function getType(): string
    {
        return 'doughnut';
    }
}