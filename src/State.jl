function default_crops()
    [CropType(:wheat, 1.0, 10.0, 0.25, 2.0)]
end

function default_multi_crops()
    [
        CropType(:vegetables, 1.0, 18.0, 0.70, 5.0),
        CropType(:dairy,      1.0, 14.0, 0.45, 4.0),
        CropType(:wheat,      1.0, 10.0, 0.25, 2.0),
        CropType(:grazing,    1.0,  7.0, 0.10, 1.0),
    ]
end

function _lot_distance(x, y, mx, my, metric::Symbol)
    if metric == :manhattan
        Float64(abs(x - mx) + abs(y - my))
    else
        sqrt(Float64((x - mx)^2 + (y - my)^2))
    end
end

function _stage_default_crops(stage::Symbol)
    if stage in (:multi_crop, :residential, :commercial, :employment, :developers, :io)
        return default_multi_crops()
    else
        return default_crops()
    end
end

function init_stage_model(params::StageModelParams,
                           crop_types::Vector{CropType} = _stage_default_crops(params.stage))
    Random.seed!(params.seed)

    mx = params.market_x == 0 ? div(params.width + 1, 2) : params.market_x
    my = params.market_y == 0 ? div(params.height + 1, 2) : params.market_y

    prices = Dict{Symbol, Float64}(c.name => c.market_price for c in crop_types)
    market = CentralMarket(0, mx, my, prices)

    lots = Lot[]
    for y in 1:params.height
        for x in 1:params.width
            id = (y - 1) * params.width + x
            lu = (x == mx && y == my) ? :central_market : :empty
            d = _lot_distance(x, y, mx, my, params.distance_metric)
            push!(lots, Lot(id, x, y, lu, nothing, d, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, nothing))
        end
    end

    ModelState(params, 0, params.initial_population, lots, market, Dict{Int, Farm}(), crop_types, TickMetrics[])
end
