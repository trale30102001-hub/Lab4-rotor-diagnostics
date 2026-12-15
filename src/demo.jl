# Synthetic balanced three-wire motor signals. No real student measurements.
function demo(root)
    fs=20000
    for f in (25,40), lab in ("LR3","LR4")
        dir=joinpath(root,lab,string(f))
        mkpath(dir)
        n=lab=="LR3" ? 8000 : 16000
        t=collect(0:n-1)/fs
        angle=2pi*f*t
        U=[sqrt(2)*220 .* sin.(angle .+ phase) for phase in (0,-2pi/3,2pi/3)]
        modulator=lab=="LR3" ? ones(n) : 1 .+ 0.06 .* cos.(2pi*6 .* t)
        I=[sqrt(2)*4 .* sin.(angle .+ phase .- pi/6).*modulator for phase in (0,2pi/3)]
        physical=(U[1]-U[2],U[3]-U[2],I...)
        for (k,ch) in enumerate(MAP[lab])
            c=abs(ch)
            matwrite(joinpath(dir,"C$(c)_1.mat"),Dict("C$(c)_time"=>t,
                "C$(c)_data"=>sign(ch)*physical[k],"Vertical_unit"=>(k<=2 ? "V" : "A")))
        end
    end
end
