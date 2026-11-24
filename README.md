
php artisan make:filament-exporter OrderItem


<?php

namespace App\Filament\Exports;

use App\Models\OrderItem;
use Carbon\Carbon;
use Filament\Actions\Exports\ExportColumn;
use Filament\Actions\Exports\Exporter;
use Filament\Actions\Exports\Models\Export;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Utilities\Get;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;

class OrderItemExporter extends Exporter
{
    protected static ?string $model = OrderItem::class;

    public static function getColumns(): array
    {
        return [
            ExportColumn::make('invoice_no')
                ->label('*InvoiceNo')
                ->state(fn (OrderItem $record) => $record->order_id),

            ExportColumn::make('customer')
                ->label('*Customer')
                ->state(fn (OrderItem $record) =>
                    $record->id == $record->first_item_id
                        ? $record->user_name
                        : ''
                ),

            ExportColumn::make('invoice_date')
                ->label('*InvoiceDate')
                ->state(fn (OrderItem $record) =>
                    $record->id == $record->first_item_id
                        ? $record->order?->created_at?->format('d/m/Y')
                        : ''
                ),

            ExportColumn::make('due_date')
                ->label('*DueDate')
                ->state(fn (OrderItem $record) =>
                    $record->id == $record->first_item_id
                        ? $record->order?->created_at?->format('d/m/Y')
                        : ''
                ),

            ExportColumn::make('terms')
                ->label('Terms')
                ->state(fn (OrderItem $record) =>
                    $record->id == $record->first_item_id
                        ? 'Due on receipt'
                        : ''
                ),

            ExportColumn::make('location')
                ->label('Location')
                ->state(fn (OrderItem $record) =>
                    $record->id == $record->first_item_id
                        ? $record->order?->place
                        : ''
                ),

            ExportColumn::make('memo')
                ->label('Memo')
                ->state(fn () => ''),

            ExportColumn::make('product_name')
                ->label('Item(Product/Service)'),

            ExportColumn::make('item_description')
                ->label('ItemDescription')
                ->state(fn () => ''),

            ExportColumn::make('quantity')
                ->label('ItemQuantity')
                ->formatStateUsing(
                    fn ($state) => number_format((float) $state, 2, '.', '')
                ),

            ExportColumn::make('price')
                ->label('ItemRate')
                ->formatStateUsing(
                    fn ($state) => number_format((float) $state, 2, '.', '')
                ),

            ExportColumn::make('total')
                ->label('*ItemAmount')
                ->formatStateUsing(
                    fn ($state) => number_format((float) $state, 2, '.', '')
                ),

            ExportColumn::make('service_date')
                ->label('Service Date')
                ->state(fn (OrderItem $record) =>
                    $record->created_at?->format('d/m/Y')
                ),

            ExportColumn::make('customer_note')
                ->label('Note to customer')
                ->state(fn () => ''),
        ];
    }

    public static function getOptionsFormComponents(): array
    {
        return [
            Select::make('period')
                ->label('Export period')
                ->options([
                    'range' => 'Date range',
                    'month' => 'Specific month',
                    'year' => 'Specific year',
                ])
                ->default('range')
                ->required()
                ->live(),

            DatePicker::make('from_date')
                ->label('From date')
                ->required()
                ->visible(fn (Get $get) => $get('period') === 'range'),

            DatePicker::make('to_date')
                ->label('To date')
                ->required()
                ->visible(fn (Get $get) => $get('period') === 'range')
                ->afterOrEqual('from_date'),

            DatePicker::make('month')
                ->label('Month')
                ->monthYearPicker()
                ->required()
                ->visible(fn (Get $get) => $get('period') === 'month'),

            TextInput::make('year')
                ->label('Year')
                ->numeric()
                ->minValue(2000)
                ->maxValue(2100)
                ->required()
                ->visible(fn (Get $get) => $get('period') === 'year'),
        ];
    }

    public static function modifyQuery(Builder $query): Builder
    {
        return $query
            ->with('order')
            ->select('order_items.*')
            ->addSelect([
                'first_item_id' => DB::table('order_items as first_items')
                    ->selectRaw('MIN(first_items.id)')
                    ->whereColumn(
                        'first_items.order_id',
                        'order_items.order_id'
                    ),
            ]);
    }

    public static function getCompletedNotificationBody(Export $export): string
    {
        $body = 'Your invoice export has completed. '
            . number_format($export->successful_rows)
            . ' rows exported successfully.';

        if ($failedRowsCount = $export->getFailedRowsCount()) {
            $body .= ' ' . number_format($failedRowsCount)
                . ' rows failed.';
        }

        return $body;
    }

    public function getFileName(Export $export): string
    {
        return 'invoices-' . now()->format('Y-m-d-His');
    }
}



use Illuminate\Database\Eloquent\Relations\BelongsTo;

public function order(): BelongsTo
{
    return $this->belongsTo(Order::class, 'order_id');
}


use App\Filament\Exports\OrderItemExporter;
use Carbon\Carbon;
use Filament\Actions\ExportAction;
use Filament\Actions\Exports\Enums\ExportFormat;
use Illuminate\Database\Eloquent\Builder;


protected function getHeaderActions(): array
{
    return [
        ExportAction::make('exportInvoices')
            ->label('Export Invoices')
            ->icon('heroicon-o-arrow-down-tray')
            ->exporter(OrderItemExporter::class)
            ->formats([
                ExportFormat::Csv,
            ])
            ->columnMapping(false)
            ->modifyQueryUsing(
                function (Builder $query, array $options): Builder {
                    return $query->whereHas(
                        'order',
                        function (Builder $orderQuery) use ($options) {
                            switch ($options['period'] ?? 'range') {
                                case 'range':
                                    $from = Carbon::parse(
                                        $options['from_date']
                                    )->startOfDay();

                                    $to = Carbon::parse(
                                        $options['to_date']
                                    )->endOfDay();

                                    $orderQuery->whereBetween(
                                        'created_at',
                                        [$from, $to]
                                    );
                                    break;

                                case 'month':
                                    $month = Carbon::parse(
                                        $options['month']
                                    );

                                    $orderQuery->whereBetween(
                                        'created_at',
                                        [
                                            $month->copy()->startOfMonth(),
                                            $month->copy()->endOfMonth(),
                                        ]
                                    );
                                    break;

                                case 'year':
                                    $year = (int) $options['year'];

                                    $orderQuery->whereBetween(
                                        'created_at',
                                        [
                                            Carbon::create($year, 1, 1)->startOfDay(),
                                            Carbon::create($year, 12, 31)->endOfDay(),
                                        ]
                                    );
                                    break;
                            }
                        }
                    );
                }
            ),
    ];
}
