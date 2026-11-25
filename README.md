ExportColumn::make('debug')
    ->label('Debug')
    ->state(fn (OrderItems $record) =>
        $record->id . ' / ' . $record->first_item_id
    ),