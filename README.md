<x-filament-widgets::widget>

    <div
        dir="ltr"
        style="
            display: flex;
            flex-wrap: nowrap;
            gap: 16px;
            overflow-x: auto;
            padding: 5px 3px 12px;
            scroll-snap-type: x mandatory;
        "
    >

        @foreach ($offers as $offer)

            <div style="
                position: relative;
                flex: 0 0 300px;
                width: 300px;
                scroll-snap-align: start;
                overflow: hidden;
                border-radius: 14px;
            ">

                <img
                    src="{{ asset('storage/' . $offer->img) }}"
                    alt="{{ $offer->name }}"
                    loading="lazy"
                    style="
                        display: block;
                        width: 100%;
                        height: 170px;
                        object-fit: cover;
                        border-radius: 14px;
                    "
                >

                {{-- Name Badge --}}
                <div style="
                    position: absolute;
                    top: 12px;
                    left: 12px;
                    padding: 7px 13px;
                    border-radius: 8px;
                    background: rgba(0, 0, 0, 0.65);
                    color: white;
                    font-size: 13px;
                    font-weight: 600;
                    backdrop-filter: blur(8px);
                    max-width: calc(100% - 24px);
                    overflow: hidden;
                    text-overflow: ellipsis;
                    white-space: nowrap;
                ">
                    {{ $offer->name }}
                </div>

            </div>

        @endforeach

    </div>

</x-filament-widgets::widget>