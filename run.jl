using MAT, FFTW, SHA, Statistics, Printf
include("settings.jl")
for file in ("input","plots","electrical","spectrum","demo","pipeline")
    include(joinpath("src",file*".jl"))
end

if abspath(PROGRAM_FILE)==@__FILE__
    main(ARGS)
end
