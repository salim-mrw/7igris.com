protected function getHeaderWidgets(): array
{
    return [
        \App\Filament\Resources\ProductResource\Widgets\OrdersCountChart::class,
        \App\Filament\Resources\ProductResource\Widgets\CashInflowChart::class,
    ];
}