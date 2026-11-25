ExportColumn::make('debug')
    ->label('Debug')
    ->state(fn (OrderItems $record) =>
        'ID: ' . $record->id .
        ' | First: ' . $record->first_item_id
    ),