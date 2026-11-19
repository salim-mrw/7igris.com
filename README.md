TextColumn::make('description')
    ->limit(40)
    ->action(
        Tables\Actions\Action::make('viewDescription')
            ->modalHeading('Product Description')
            ->modalContent(fn ($record) => view(
                'filament.modals.description',
                ['description' => $record->description]
            ))
            ->modalSubmitAction(false)
            ->modalCancelActionLabel('Close')
    );