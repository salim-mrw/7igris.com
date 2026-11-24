
<?php

namespace App\Filament\Exports;

use App\Models\OrderItem;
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
            ExportColumn::make('order_id')
                ->label('*InvoiceNo'),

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
                ->label('ItemQuantity'),

            ExportColumn::make('price')
                ->label('ItemRate'),

            ExportColumn::make('total')
                ->label('*ItemAmount'),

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

    public static function modifyQuery(Builder $query): Builder
    {
        return $query
            ->with('order')
            ->addSelect([
                'first_item_id' => DB::table('order_items as first_items')
                    ->selectRaw('MIN(first_items.id)')
                    ->whereColumn(
                        'first_items.order_id',
                        'order_items.order_id'
                    ),
            ]);
    }

    public static function getOptionsFormComponents(): array
    {
        return [
            Select::make('period')
                ->label('فترة التصدير')
                ->options([
                    'range' => 'من تاريخ إلى تاريخ',
                    'month' => 'شهر محدد',
                    'year' => 'سنة محددة',
                ])
                ->default('range')
                ->live()
                ->required(),

            DatePicker::make('from_date')
                ->label('من تاريخ')
                ->visible(fn (Get $get) => $get('period') === 'range')
                ->required(fn (Get $get) => $get('period') === 'range'),

            DatePicker::make('to_date')
                ->label('إلى تاريخ')
                ->visible(fn (Get $get) => $get('period') === 'range')
                ->required(fn (Get $get) => $get('period') === 'range')
                ->afterOrEqual('from_date'),

            DatePicker::make('month')
                ->label('الشهر')
                ->native(false)
                ->displayFormat('m/Y')
                ->format('Y-m-d')
                ->default(now()->startOfMonth()->toDateString())
                ->visible(fn (Get $get) => $get('period') === 'month')
                ->required(fn (Get $get) => $get('period') === 'month'),

            TextInput::make('year')
                ->label('السنة')
                ->numeric()
                ->minValue(2000)
                ->maxValue(2100)
                ->default(now()->year)
                ->visible(fn (Get $get) => $get('period') === 'year')
                ->required(fn (Get $get) => $get('period') === 'year'),
        ];
    }

    public function getFileName(Export $export): string
    {
        return 'invoices-' . now()->format('Y-m-d-His');
    }

    public static function getCompletedNotificationBody(Export $export): string
    {
        return 'اكتمل تصدير الفواتير. عدد الصفوف الناجحة: '
            . number_format($export->successful_rows);
    }
}







->headerActions([
    ExportAction::make('exportInvoices')
        ->label('تصدير الفواتير')
        ->icon('heroicon-o-arrow-down-tray')
        ->exporter(OrderItemExporter::class)
        ->formats([
            ExportFormat::Csv,
        ])
        ->modifyQueryUsing(
            function (Builder $query, array $options): Builder {

                // الاحتفاظ بالطلبات الظاهرة وفق فلاتر الجدول
                $orderIds = (clone $query)
                    ->reorder()
                    ->select('orders.id');

                // التحويل من استعلام الطلبات إلى عناصر الطلبات
                $itemsQuery = OrderItem::query()
                    ->whereIn('order_id', $orderIds);

                // فلترة الفترة الزمنية
                return $itemsQuery->whereHas(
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
])





DatePicker::make('month')
    ->label('الشهر')
    ->monthYearPicker()
    ->native(false)
    ->displayFormat('m/Y')
    ->format('Y-m-d')
    ->default(now()->startOfMonth()->toDateString())
    ->visible(fn (Get $get) => $get('period') === 'month')
    ->required(fn (Get $get) => $get('period') === 'month'),