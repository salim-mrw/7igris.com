<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class TopBranchesChart extends ChartWidget
{
    protected ?string $heading = 'Top Branches by Orders';

    protected function getData(): array
    {
        $branches = DB::table('orders')
            ->select('place')
            ->selectRaw('COUNT(*) as total')
            ->whereNotNull('place')
            ->groupBy('place')
            ->orderByDesc('total')
            ->get();

        return [
            'datasets' => [
                [
                    'label' => 'Orders',
                    'data' => $branches->pluck('total')->toArray(),
                ],
            ],
            'labels' => $branches->pluck('place')->toArray(),
        ];
    }

    protected function getType(): string
    {
        return 'bar';
    }
}


<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class TopDriversChart extends ChartWidget
{
    protected ?string $heading = 'Top Drivers by Orders';

    protected function getData(): array
    {
        $drivers = DB::table('orders')
            ->join('users', 'orders.driver_id', '=', 'users.id')
            ->select('users.id', 'users.name')
            ->selectRaw('COUNT(orders.id) as total')
            ->groupBy('users.id', 'users.name')
            ->orderByDesc('total')
            ->limit(10)
            ->get();

        return [
            'datasets' => [
                [
                    'label' => 'Orders',
                    'data' => $drivers->pluck('total')->toArray(),
                ],
            ],
            'labels' => $drivers->pluck('name')->toArray(),
        ];
    }

    protected function getType(): string
    {
        return 'bar';
    }
}


<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class TopLaboratoriesChart extends ChartWidget
{
    protected ?string $heading = 'Top Laboratories by Orders';

    protected function getData(): array
    {
        $labs = DB::table('orders')
            ->join('brands', 'orders.brand_id', '=', 'brands.id')
            ->select('brands.id', 'brands.name')
            ->selectRaw('COUNT(orders.id) as total')
            ->groupBy('brands.id', 'brands.name')
            ->orderByDesc('total')
            ->limit(10)
            ->get();

        return [
            'datasets' => [
                [
                    'label' => 'Orders',
                    'data' => $labs->pluck('total')->toArray(),
                ],
            ],
            'labels' => $labs->pluck('name')->toArray(),
        ];
    }

    protected function getType(): string
    {
        return 'bar';
    }
}


