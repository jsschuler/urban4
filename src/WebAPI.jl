mutable struct ServerRuntime
    state::ModelState
    running::Base.RefValue{Bool}
    gui_clients::Vector{Any}
    blender_clients::Vector{Any}
end

function _send_ws(ws, payload)
    HTTP.WebSockets.send(ws, JSON3.write(payload))
end

function _broadcast!(clients::Vector{Any}, payload)
    dead = Int[]
    for (i, ws) in enumerate(clients)
        try
            _send_ws(ws, payload)
        catch
            push!(dead, i)
        end
    end
    isempty(dead) || deleteat!(clients, dead)
end

function start_server(; params::StageModelParams = StageModelParams(),
                        gui_port::Int = 8766, blender_port::Int = 8765)
    runtime = ServerRuntime(init_stage_model(params), Ref(false), Any[], Any[])

    @async HTTP.WebSockets.listen("127.0.0.1", UInt16(gui_port)) do ws
        push!(runtime.gui_clients, ws)
        _send_ws(ws, metrics_snapshot(runtime.state))
        try
            for msg in ws
                data = JSON3.read(msg, Dict{String, Any})
                _handle_gui!(runtime, data)
            end
        finally
            filter!(x -> x !== ws, runtime.gui_clients)
        end
    end

    @async HTTP.WebSockets.listen("127.0.0.1", UInt16(blender_port)) do ws
        push!(runtime.blender_clients, ws)
        _send_ws(ws, blender_snapshot(runtime.state))
        try
            for _ in ws end
        finally
            filter!(x -> x !== ws, runtime.blender_clients)
        end
    end

    @async _simulation_loop!(runtime)
    println("GUI websocket:     ws://127.0.0.1:$gui_port")
    println("Blender websocket: ws://127.0.0.1:$blender_port")
    return runtime
end

function _handle_gui!(runtime::ServerRuntime, data)
    cmd = string(get(data, "command", ""))

    if cmd == "start"
        runtime.running[] = true
        _broadcast!(runtime.gui_clients, Dict("type" => "run_status", "running" => true))

    elseif cmd == "pause"
        runtime.running[] = false
        _broadcast!(runtime.gui_clients, Dict("type" => "run_status", "running" => false))

    elseif cmd == "step"
        _step_and_broadcast!(runtime)

    elseif cmd == "run_n"
        runtime.running[] = false
        _broadcast!(runtime.gui_clients, Dict("type" => "run_status", "running" => false))
        n = Int(get(data, "n", 10))
        for _ in 1:n
            step!(runtime.state)
        end
        _broadcast!(runtime.gui_clients,   metrics_snapshot(runtime.state))
        _broadcast!(runtime.blender_clients, blender_snapshot(runtime.state))

    elseif cmd == "reset"
        runtime.state = init_stage_model(runtime.state.params)
        _broadcast!(runtime.gui_clients,   metrics_snapshot(runtime.state))
        _broadcast!(runtime.blender_clients, blender_snapshot(runtime.state))

    elseif cmd == "parameter_update"
        old_stage = runtime.state.params.stage
        _apply_params!(runtime.state.params, get(data, "parameters", Dict()))
        if runtime.state.params.stage != old_stage
            runtime.state = init_stage_model(runtime.state.params)
            _broadcast!(runtime.gui_clients,   metrics_snapshot(runtime.state))
            _broadcast!(runtime.blender_clients, blender_snapshot(runtime.state))
            _broadcast!(runtime.gui_clients, Dict("type" => "event_log",
                "message" => "stage changed → model reset"))
        else
            _broadcast!(runtime.gui_clients, Dict("type" => "event_log",
                "message" => "parameters updated"))
        end

    elseif cmd == "export_blender"
        path = "outputs/blender/state_tick$(runtime.state.tick).json"
        export_blender_state(runtime.state, path)
        _broadcast!(runtime.gui_clients, Dict("type" => "event_log",
            "message" => "Blender state → $path"))

    elseif cmd == "download_lot_csv"
        path = "outputs/diagnostics/lots_tick$(runtime.state.tick).csv"
        write_lot_csv(runtime.state, path)
        _broadcast!(runtime.gui_clients, Dict("type" => "event_log",
            "message" => "Lot CSV → $path"))

    elseif cmd == "download_metrics_csv"
        path = "outputs/diagnostics/metrics.csv"
        write_stage_metrics_csv(runtime.state, path)
        _broadcast!(runtime.gui_clients, Dict("type" => "event_log",
            "message" => "Metrics CSV → $path"))
    end
end

function _apply_params!(params::StageModelParams, updates)
    for (k, v) in updates
        s = Symbol(k)
        hasproperty(params, s) || continue
        cur = getproperty(params, s)
        if cur isa Int
            setproperty!(params, s, Int(round(v)))
        elseif cur isa Float64
            setproperty!(params, s, Float64(v))
        elseif cur isa Symbol
            setproperty!(params, s, Symbol(v))
        end
    end
end

function _simulation_loop!(runtime::ServerRuntime)
    while true
        if runtime.running[]
            _step_and_broadcast!(runtime)
            sleep(0.02)
        else
            sleep(0.10)
        end
    end
end

function _step_and_broadcast!(runtime::ServerRuntime)
    step!(runtime.state)
    _broadcast!(runtime.gui_clients, metrics_snapshot(runtime.state))
    p = runtime.state.params
    if p.blender_update_every > 0 && runtime.state.tick % p.blender_update_every == 0
        _broadcast!(runtime.blender_clients, blender_snapshot(runtime.state))
    end
end
