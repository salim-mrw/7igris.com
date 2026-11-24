<?php

namespace App\Filament\Resources\Orders;

use App\Filament\Resources\Orders\Pages\ManageOrders;
use App\Models\OrderItems;
use App\Models\Orders;
use BackedEnum;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ViewAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Infolists\Components\TextEntry;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Filament\Support\Colors\Color;
use UnitEnum;
use App\Filament\Exports\OrderItemExporter;
use Carbon\Carbon;
use Filament\Actions\ExportAction;
use Filament\Actions\Exports\Enums\ExportFormat;
use Illuminate\Database\Eloquent\Builder;

class OrdersResource extends Resource
{
    protected static ?string $model = Orders::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedShoppingBag;

    protected static ?string $recordTitleAttribute = 'Order';

    protected static ?string $modelLabel = 'Order';

    protected static ?string $pluralModelLabel = 'Order';

    protected static ?string $navigationLabel = 'Order';

    //protected static string | BackedEnum | null $navigationIcon = null; // Hide item icon
    protected static string | UnitEnum | null $navigationGroup = 'Sales';
    
    protected static ?int $navigationSort = 1;

    public static function getNavigationBadge(): ?string
    {
        return (string) static::getModel()::count();
    }

    public static function getNavigationBadgeColor(): string | array | null
    {
        return Color::hex('#009999'); // Accepts 'primary', 'success', 'warning', 'danger', 'info', 'gray'
    }

    public static function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('user_id')
                    ->required()
                    ->numeric(),
                TextInput::make('phone_number')
                    ->tel(),
                TextInput::make('brand_id')
                    ->numeric(),
                Select::make('status')
                    ->options([
            'unknown' => 'Unknown',
            'pending' => 'Pending',
            'in_progress' => 'In progress',
            'completed' => 'Completed',
            'cancelled' => 'Cancelled',
        ])
                    ->default('unknown')
                    ->required(),
                TextInput::make('driver_id')
                    ->numeric(),
                TextInput::make('driver_name'),
                TextInput::make('driver_phone')
                    ->tel(),
                TextInput::make('place'),
                TextInput::make('location_id')
                    ->numeric(),
                TextInput::make('subtotal')
                    ->numeric(),
                TextInput::make('discount')
                    ->numeric()
                    ->default(0),
                TextInput::make('total')
                    ->numeric(),
                TextInput::make('coupon'),
            ]);
    }

    public static function infolist(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextEntry::make('user_id')
                    ->numeric(),
                TextEntry::make('phone_number')
                    ->placeholder('-'),
                TextEntry::make('brand_id')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('status')
                    ->badge(),
                TextEntry::make('driver_id')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('driver_name')
                    ->placeholder('-'),
                TextEntry::make('driver_phone')
                    ->placeholder('-'),
                TextEntry::make('place')
                    ->placeholder('-'),
                TextEntry::make('location_id')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('subtotal')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('discount')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('total')
                    ->numeric()
                    ->placeholder('-'),
                TextEntry::make('coupon')
                    ->placeholder('-'),
                TextEntry::make('created_at')
                    ->dateTime()
                    ->placeholder('-'),
                TextEntry::make('updated_at')
                    ->dateTime()
                    ->placeholder('-'),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->recordTitleAttribute('Orders')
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
                            $itemsQuery = OrderItems::query()
                                ->whereIn('order_id', $orderIds);

                            // فلترة الفترة الزمنية
                            return $itemsQuery->whereHas(
                                'orders',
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
            ->columns([
                TextColumn::make('user_id')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('phone_number')
                    ->searchable(),
                TextColumn::make('brand_id')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('status')
                    ->badge(),
                TextColumn::make('driver_id')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('driver_name')
                    ->searchable(),
                TextColumn::make('driver_phone')
                    ->searchable(),
                TextColumn::make('place')
                    ->searchable(),
                TextColumn::make('location_id')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('subtotal')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('discount')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('total')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('coupon')
                    ->searchable(),
                TextColumn::make('created_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('updated_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                //
            ])
            ->recordActions([
                ViewAction::make(),
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                ]),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ManageOrders::route('/'),
        ];
    }
}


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
use App\Models\OrderItems;

class OrderItemExporter extends Exporter
{
    protected static ?string $model = OrderItems::class;

    public static function getColumns(): array
    {
        return [
            ExportColumn::make('order_id')
                ->label('InvoiceNo'),

            ExportColumn::make('customer')
                ->label('Customer')
                ->state(fn (OrderItems $record) =>
                    $record->id == $record->first_item_id
                        ? $record->user_name
                        : ''
                ),

            ExportColumn::make('invoice_date')
                ->label('*InvoiceDate')
                ->state(fn (OrderItems $record) =>
                    $record->id == $record->first_item_id
                        ? $record->order?->created_at?->format('d/m/Y')
                        : ''
                ),

            ExportColumn::make('due_date')
                ->label('*DueDate')
                ->state(fn (OrderItems $record) =>
                    $record->id == $record->first_item_id
                        ? $record->order?->created_at?->format('d/m/Y')
                        : ''
                ),

            ExportColumn::make('terms')
                ->label('Terms')
                ->state(fn (OrderItems $record) =>
                    $record->id == $record->first_item_id
                        ? 'Due on receipt'
                        : ''
                ),

            ExportColumn::make('location')
                ->label('Location')
                ->state(fn (OrderItems $record) =>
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
                ->state(fn (OrderItems $record) =>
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
            ->with('orders')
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
