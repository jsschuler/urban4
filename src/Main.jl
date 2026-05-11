using UrbanABM

params = StageModelParams()
runtime = start_server(params = params)
println("Open gui/index.html in a browser.  Press Ctrl-C to stop.")
wait()
