function lot_dict(l::Lot)
    Dict(
        "id"                 => l.id,
        "x"                  => l.x,
        "y"                  => l.y,
        "land_use"           => string(l.land_use),
        "crop_type"          => l.crop_type === nothing ? "" : string(l.crop_type),
        "distance_to_market" => l.distance_to_market,
        "land_rent"          => l.land_rent,
        "farm_surplus"       => l.farm_surplus,
        "residential_rent"   => l.residential_rent,
        "consumer_access"    => l.consumer_access,
        "commercial_rent"    => l.commercial_rent,
        "employment_bonus"   => l.employment_bonus,
        "shop_wage"          => l.shop_wage,
        "occupant_id"        => l.occupant_id === nothing ? -1 : l.occupant_id,
    )
end

function blender_snapshot(state::ModelState)
    Dict(
        "type"      => "blender_snapshot",
        "tick"      => state.tick,
        "lot_scale" => 2,
        "width"     => state.params.width,
        "height"    => state.params.height,
        "market_x"  => state.market.x,
        "market_y"  => state.market.y,
        "lots"      => [lot_dict(l) for l in state.lots],
        "roads"     => [],
    )
end

function write_lot_csv(state::ModelState, path::AbstractString)
    mkpath(dirname(path))
    open(path, "w") do io
        println(io, "tick,lot_id,x,y,land_use,crop_type,distance_to_market,land_rent,farm_surplus,residential_rent,consumer_access,commercial_rent,employment_bonus,shop_wage,occupant_id")
        for l in state.lots
            crop = l.crop_type === nothing ? "" : l.crop_type
            occ  = l.occupant_id === nothing ? "" : l.occupant_id
            println(io,
                "$(state.tick),$(l.id),$(l.x),$(l.y),$(l.land_use),$crop," *
                "$(l.distance_to_market),$(l.land_rent),$(l.farm_surplus),$(l.residential_rent)," *
                "$(l.consumer_access),$(l.commercial_rent),$(l.employment_bonus),$(l.shop_wage),$occ"
            )
        end
    end
    return path
end

function write_stage_metrics_csv(state::ModelState, path::AbstractString)
    mkpath(dirname(path))
    open(path, "w") do io
        println(io, join([
            "tick", "farm_count", "occupied_farm_lots",
            "mean_land_rent", "max_land_rent", "mean_farm_surplus",
            "total_agricultural_output", "total_agricultural_transport_cost",
            "land_rent_distance_correlation", "land_rent_distance_slope",
            "population", "housed_households",
            "mean_residential_rent", "residential_rent_distance_slope",
            "residential_rent_distance_correlation", "residential_radius",
            "shop_count", "mean_commercial_rent",
            "commercial_rent_distance_slope", "commercial_rent_distance_correlation",
            "consumer_access_distance_slope",
            "employment_rate", "mean_shop_wage", "mean_household_income",
        ], ","))
        for m in state.metrics_history
            println(io,
                "$(m.tick),$(m.farm_count),$(m.occupied_farm_lots)," *
                "$(m.mean_land_rent),$(m.max_land_rent),$(m.mean_farm_surplus)," *
                "$(m.total_agricultural_output),$(m.total_agricultural_transport_cost)," *
                "$(m.land_rent_distance_correlation),$(m.land_rent_distance_slope)," *
                "$(m.population),$(m.housed_households)," *
                "$(m.mean_residential_rent),$(m.residential_rent_distance_slope)," *
                "$(m.residential_rent_distance_correlation),$(m.residential_radius)," *
                "$(m.shop_count),$(m.mean_commercial_rent)," *
                "$(m.commercial_rent_distance_slope),$(m.commercial_rent_distance_correlation)," *
                "$(m.consumer_access_distance_slope)," *
                "$(m.employment_rate),$(m.mean_shop_wage),$(m.mean_household_income)"
            )
        end
    end
    return path
end

function export_blender_state(state::ModelState, path::AbstractString)
    mkpath(dirname(path))
    open(path, "w") do io
        JSON3.write(io, blender_snapshot(state))
    end
    return path
end
