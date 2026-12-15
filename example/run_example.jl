# Recompute the bundled synthetic MAT files, keeping reference outputs intact.
include(joinpath(@__DIR__, "..", "run.jl"))

function run_example()
    src = joinpath(@__DIR__, "input")
    base = normpath(joinpath(@__DIR__, "..", "results_example"))
    dest = base
    i = 1
    while ispath(dest)
        i += 1
        dest = base * "_$i"
    end
    n = analyze(src, dest, [40.0]; synthetic=true)
    n == 2 || error("Ожидались два полных опыта")
end

run_example()
