<?php

namespace App\Filament\Widgets;

use Illuminate\Support\Facades\DB;
use Filament\Widgets\ChartWidget;

class ProfitMarginsChart extends ChartWidget
{
    protected ?string $heading = 'Company & Laboratory Profit Margins';

    protected function getData(): array
    {
        // Monthly revenue by item category
        $monthlyRevenue = DB::table('orders')
            ->join('order_items', 'orders.id', '=', 'order_items.order_id')
            ->selectRaw("
                DATE_FORMAT(orders.created_at, '%Y-%m') as month,

                SUM(
                    CASE
                        WHEN order_items.product_id IS NOT NULL
                        AND orders.brand_id = 1
                        THEN order_items.total
                        ELSE 0
                    END
                ) as single_brand1,

                SUM(
                    CASE
                        WHEN order_items.product_id IS NOT NULL
                        AND orders.brand_id != 1
                        THEN order_items.total
                        ELSE 0
                    END
                ) as single_other,

                SUM(
                    CASE
                        WHEN order_items.product_id IS NULL
                        THEN order_items.total
                        ELSE 0
                    END
                ) as packages
            ")
            ->groupBy('month')
            ->orderBy('month')
            ->get()
            ->keyBy('month');

        // Monthly discounts for orders containing single analyses
        $monthlyDiscounts = DB::table('orders')
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->selectRaw("
                DATE_FORMAT(created_at, '%Y-%m') as month,

                SUM(
                    CASE
                        WHEN brand_id = 1
                        THEN discount
                        ELSE 0
                    END
                ) as discount_brand1,

                SUM(
                    CASE
                        WHEN brand_id != 1
                        THEN discount
                        ELSE 0
                    END
                ) as discount_other
            ")
            ->groupBy('month')
            ->get()
            ->keyBy('month');

        $labels = [];
        $companyMargins = [];
        $labMargins = [];

        foreach ($monthlyRevenue as $month => $data) {

            // Gross revenue
            $singleBrand1 = (float) $data->single_brand1;
            $singleOther = (float) $data->single_other;
            $packages = (float) $data->packages;

            // Discounts
            $discountBrand1 = (float) (
                $monthlyDiscounts[$month]->discount_brand1 ?? 0
            );

            $discountOther = (float) (
                $monthlyDiscounts[$month]->discount_other ?? 0
            );

            // Net revenue after discounts
            $singleBrand1Net = $singleBrand1 - $discountBrand1;

            $singleOtherNet = $singleOther - $discountOther;

            // Total net revenue
            $totalRevenue = $singleBrand1Net
                + $singleOtherNet
                + $packages;

            // Profit distribution
            $labProfit = ($singleBrand1Net * 0.50)
                + ($singleOtherNet * 0.75)
                + ($packages * 0.75);

            $companyProfit = ($singleBrand1Net * 0.35)
                + ($singleOtherNet * 0.10)
                + ($packages * 0.10);

            // Profit margins
            $labMargin = $totalRevenue > 0
                ? ($labProfit / $totalRevenue) * 100
                : 0;

            $companyMargin = $totalRevenue > 0
                ? ($companyProfit / $totalRevenue) * 100
                : 0;

            $labels[] = $month;

            $labMargins[] = round($labMargin, 2);

            $companyMargins[] = round($companyMargin, 2);
        }

        return [
            'datasets' => [
                [
                    'label' => 'Company Profit Margin',
                    'data' => $companyMargins,
                ],
                [
                    'label' => 'Laboratory Profit Margin',
                    'data' => $labMargins,
                ],
            ],
            'labels' => $labels,
        ];
    }

    protected function getType(): string
    {
        return 'line';
    }
}