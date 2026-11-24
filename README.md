use App\Models\User;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

public function user(): BelongsTo
{
    return $this->belongsTo(User::class, 'user_id', 'id');
}


ExportColumn::make('customer')
    ->label('*Customer')
    ->state(fn (OrderItems $record) =>
        $record->id == $record->first_item_id
            ? $record->user?->name ?? ''
            : ''
    ),

return $query
    ->with(['orders', 'user'])
    ->addSelect([
        'first_item_id' => DB::table('order_items as first_items')
            ->selectRaw('MIN(first_items.id)')
            ->whereColumn(
                'first_items.order_id',
                'order_items.order_id'
            ),
    ]);





