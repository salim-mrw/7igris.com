<?php

namespace App\Filament\Widgets;

use Filament\Widgets\ChartWidget;
use Illuminate\Support\Facades\DB;

class ProfitMarginsChart extends ChartWidget
{
    protected ?string $heading = 'Company & Laboratory Profit Margins';

    protected function getData(): array
    {
        // Total monthly revenue
        $monthlyRevenue = DB::table('orders')
            ->selectRaw("
                DATE_FORMAT(created_at, '%Y-%m') as month,
                SUM(total) as total_revenue
            ")
            ->groupBy('month')
            ->orderBy('month')
            ->get()
            ->keyBy('month');

        // Monthly single analyses revenue for brand ID 1
        $monthlySingleRevenue = DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->where('orders.brand_id', 1)
            ->whereNotNull('order_items.product_id')
            ->selectRaw("
                DATE_FORMAT(orders.created_at, '%Y-%m') as month,
                SUM(order_items.total) as revenue
            ")
            ->groupBy('month')
            ->get()
            ->keyBy('month');

        // Monthly discounts for single analyses of brand ID 1
        $monthlyDiscounts = DB::table('orders')
            ->where('brand_id', 1)
            ->whereExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('order_items')
                    ->whereColumn('order_items.order_id', 'orders.id')
                    ->whereNotNull('order_items.product_id');
            })
            ->selectRaw("
                DATE_FORMAT(created_at, '%Y-%m') as month,
                SUM(discount) as discount
            ")
            ->groupBy('month')
            ->get()
            ->keyBy('month');

        $labels = [];
        $companyMargins = [];
        $labMargins = [];

        foreach ($monthlyRevenue as $month => $data) {

            $totalRevenue = (float) $data->total_revenue;

            $singleRevenue = (float) (
                $monthlySingleRevenue[$month]->revenue ?? 0
            );

            $discount = (float) (
                $monthlyDiscounts[$month]->discount ?? 0
            );

            // Net single analyses revenue for brand ID 1
            $singleNet = $singleRevenue - $discount;

            // Remaining revenue
            $otherRevenue = $totalRevenue - $singleNet;

            // Profit distribution
            $labProfit = ($singleNet * 0.50)
                + ($otherRevenue * 0.75);

            $companyProfit = ($singleNet * 0.35)
                + ($otherRevenue * 0.10);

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
                    'borderColor' => '#0D9488',
                    'backgroundColor' => '#0D9488',
                ],
                [
                    'label' => 'Laboratory Profit Margin',
                    'data' => $labMargins,
                    'borderColor' => '#3B82F6',
                    'backgroundColor' => '#3B82F6',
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