using Test
include(joinpath(@__DIR__,"..","run.jl"))

@testset "ЛР4 — два режима" begin
    mktempdir() do root
        demo(root)
        files=discover(root)
        @test length(files)==4
        rec=load_record(files[(40.0,"LR3",1)],MAP["LR3"])
        @test rec.fs==20000
        t=totals(rec.x)
        @test t.ieq ≈ 4.0
        @test t.p ≈ 3*220*4*cospi(1/6)
        @test_throws ErrorException load_record(files[(25.0,"LR3",1)],MAP["LR4"])
        @test_throws ErrorException load_record(Dict(1=>"one"),MAP["LR4"])
        dest=joinpath(root,"output")
        @test analyze(root,dest;synthetic=true)==4
        @test countlines(joinpath(dest,"issues.csv"))==1
        for f in (25,40)
            folder=joinpath(dest,"$(f)Hz")
            @test isfile(joinpath(folder,"comparison.svg"))
            d=joinpath(folder,"LR4_1")
            @test countlines(joinpath(d,"polarity.csv"))==9
            @test abs(parse(Float64,last(split(readlines(joinpath(d,"balance.csv"))[2],','))))<1e-7
            @test count(endswith(".svg"),readdir(d))==17
        end
    end
end
