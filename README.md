use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\FileUpload;
use Filament\Schemas\Schema;

public static function form(Schema $schema): Schema
{
    return $schema
        ->components([
            TextInput::make('name')
                ->label('Offer Name')
                ->required()
                ->maxLength(255),

            FileUpload::make('img')
                ->label('Slider Image')
                ->image()
                ->disk('public')
                ->directory('offers')
                ->visibility('public')
                ->required()
                ->imageEditor(),
        ]);
}

use Filament\Tables\Table;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ImageColumn;
use Filament\Actions\EditAction;
use Filament\Actions\DeleteAction;

public static function table(Table $table): Table
{
    return $table
        ->columns([
            ImageColumn::make('img')
                ->label('Image')
                ->disk('public')
                ->height(80)
                ->width(140),

            TextColumn::make('name')
                ->label('Offer Name')
                ->searchable()
                ->sortable(),

            TextColumn::make('created_at')
                ->dateTime()
                ->sortable(),
        ])
        ->recordActions([
            EditAction::make(),
            DeleteAction::make(),
        ]);
}

protected static function booted(): void
{
    static::deleting(function ($offer) {
        if ($offer->img) {
            \Illuminate\Support\Facades\Storage::disk('public')
                ->delete($offer->img);
        }
    });
}