# Compact vector plots. Preserve both extrema of each time block in sample order.
function points(y)
    stride=max(1,length(y)÷1600)
    stride==1 && return eachindex(y)
    indices=Int[]
    for start in 1:stride:length(y)
        part=view(y,start:min(start+stride-1,length(y)))
        a,b=minmax(argmin(part),argmax(part))
        push!(indices,start+a-1,start+b-1)
    end
    indices
end

function plot_svg(dir,name,title,xlabel,ylabel,curves;limits=nothing,bars=false)
    xmin=minimum(first(x) for (x,_,_) in curves)
    xmax=maximum(last(x) for (x,_,_) in curves)
    if !isnothing(limits)
        radius=round((xmax-xmin)/2,digits=3)
        xmin,xmax=-radius,radius
    end
    if bars
        xmin-=0.5
        xmax+=0.5
    end
    lo,hi=if isnothing(limits)
        a=min(0,minimum(minimum(y) for (_,y,_) in curves))
        b=max(0,maximum(maximum(y) for (_,y,_) in curves))
        pad=0.07max(1e-8,b-a)
        (a-pad,b+pad)
    else
        limits
    end
    X(x)=110+840*(x-xmin)/(xmax-xmin)
    Y(y)=90+300*(hi-clamp(y,lo,hi))/(hi-lo)
    colors=("#155489","#b53043","#047363")
    open(joinpath(dir,name*".svg"),"w") do io
        say(args...)=println(io,args...)
        label(x,y,t)=say("<text x='$x' y='$y' text-anchor='middle'>$t</text>")
        say("<svg xmlns='http://www.w3.org/2000/svg' width='1000' height='465' font-family='DejaVu Sans, Arial, sans-serif' font-size='17' fill='#172c42'>")
        say("<rect width='100%' height='100%' fill='white'/>")
        label(500,27,title)
        label(56,68,ylabel)
        label(530,451,xlabel)
        ticks=bars ? (1:2:floor(Int,xmax)) : range(xmin,xmax,length=9)
        for x in ticks
            say("<path d='M$(X(x)) 90 V390' stroke='#d8dfe6'/>")
            label(X(x),415,@sprintf("%.4g",x))
        end
        for y in range(lo,hi,length=6)
            say("<path d='M110 $(Y(y)) H950' stroke='#d8dfe6'/>")
            label(56,Y(y)+6,@sprintf("%.4g",y))
        end
        for (k,(x,y,legend)) in enumerate(curves)
            color=colors[k]
            pos=length(curves)==1 ? 500 : 235+265*(k-1)
            dash=(!isnothing(limits) && k==2) ? "9 5" : "none"
            say("<text x='$pos' y='64' fill='$color' text-anchor='middle'>$legend</text>")
            if bars
                for i in eachindex(x)
                    say("<path d='M$(X(x[i])) $(Y(0)) V$(Y(y[i]))' stroke='$color' stroke-width='14'/>")
                end
            else
                pts=join((@sprintf("%.2f,%.2f",X(x[i]),Y(y[i])) for i in points(y))," ")
                say("<polyline points='$pts' stroke='$color' stroke-width='1.8' stroke-dasharray='$dash' fill='none'/>")
            end
        end
        say("</svg>")
    end
end

function spectral_plot(dir,name,title,curves,names)
    series=[(v.d,v.level,@sprintf("%s · %.3f с",label,v.duration)) for (v,label) in zip(curves,names)]
    plot_svg(dir,name,title,"f − f₁, Гц","дБ",series;limits=(-80,0))
end

function waveforms(dir,rec,f)
    u,v,i,j=rec.x
    p=power(rec.x)./1000
    for (name,T) in (("overview",rec.n/rec.fs),("cycles",2/f),("pwm",0.002))
        n=clamp(round(Int,T*rec.fs),2,rec.n)
        a=(rec.n-n)÷2+1
        idx=a:a+n-1
        t=(0:n-1).*1000/rec.fs
        plot_svg(dir,name*"_U","Линейные напряжения","Время, мс","В",[(t,u[idx],"uAB"),(t,v[idx],"uCB")])
        plot_svg(dir,name*"_I","Токи статора","Время, мс","А",[(t,i[idx],"iA"),(t,j[idx],"iC")])
        plot_svg(dir,name*"_P","Мгновенная мощность","Время, мс","кВт",[(t,p[idx],"p(t)"),(t,fill(mean(p[idx]),n),"Среднее на графике")])
    end
end

# Restore original polarity and channel order for individual oscilloscope traces.
function raw_plots(dir,rec,order)
    t=(0:rec.n-1).*(1000/rec.fs)
    for (k,c) in enumerate(order)
        label="C$(abs(c))"
        unit=k<=2 ? "В" : "А"
        signal=c<0 ? -rec.x[k] : rec.x[k]
        plot_svg(dir,label,"Исходный сигнал $label","Время, мс",unit,[(t,signal,label)])
    end
end
