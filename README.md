php artisan make:filament-exporter User --generate

use Filament\Actions\ExportAction;
use Filament\Actions\Exports\Enums\ExportFormat;
use App\Filament\Exports\UserExporter;

->headerActions([
    ExportAction::make('export')
        ->label('Export Users')
        ->icon('heroicon-o-arrow-down-tray')
        ->exporter(UserExporter::class)
        ->formats([
            ExportFormat::Csv,
        ]),
])

php artisan make:queue-batches-table

php artisan make:notifications-table

php artisan vendor:publish --tag=filament-actions-migrations

php artisan migrate