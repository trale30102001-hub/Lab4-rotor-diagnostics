# A fixed display grid interpolates the spectrum, not its physical resolution.
function spectrum(currents,fs,nominal,kind="Hann")
    step=max(1,floor(Int,fs/max(20000,20nominal)))
    n=length(first(currents))÷step
    rate=fs/step
    radius=min(BAND_HZ,0.8nominal,0.4rate-nominal)
    radius>0 || error("Недостаточная частота дискретизации")
    c=cospi.(2 .* (0:n-1)/n)
    w=if kind=="Hann"
        0.5 .- 0.5c
    elseif kind=="Hamming"
        0.54 .- 0.46c
    elseif kind=="Blackman"
        0.42 .- 0.5c .+ 0.08cospi.(4 .* (0:n-1)/n)
    else
        error("Unknown window")
    end
    N=max(n,round(Int,rate*100))
    df=rate/N
    lastbin=min(N÷2+1,ceil(Int,(nominal+2radius)/df)+1)
    a=zeros(lastbin)
    for x in currents
        y=vec(mean(reshape(view(x,1:n*step),step,:),dims=1))
        z=zeros(N)
        z[1:n].=(y.-mean(y)).*w
        a=hypot.(a,abs.(rfft(z)[1:lastbin]))
    end
    k0=round(Int,nominal/df)+1
    b=round(Int,min(0.1nominal,radius/2)/df)
    k=k0-b-1+argmax(view(a,k0-b:k0+b))
    abs(k-k0)<b && a[k]>0 || error("Нет внутреннего максимума около заданной частоты")
    f=(k-1+0.5*(a[k-1]-a[k+1])/(a[k-1]-2a[k]+a[k+1]))*df
    r=floor(Int,radius/df)
    bins=max(2,k-r):min(lastbin,k+r)
    d=(bins .- 1).*df .- f
    level=20log10.(max.(a[bins]./a[k],1e-12))
    ids=[i for i in 2:length(d)-1 if level[i-1]<level[i]>level[i+1] && abs(d[i])>0.1]
    (;f,d,level,ids,kind,duration=n/rate)
end

function spectral_report(dir,rec,part,nominal,meta)
    full=rec.x[3:4]
    short=spectrum(part[3:4],rec.fs,nominal)
    hann=spectrum(full,rec.fs,nominal)
    sine=sinpi.(2hann.f .* (0:rec.n-1)/rec.fs)
    ref=spectrum((sine,),rec.fs,nominal)
    ham=spectrum(full,rec.fs,nominal,"Hamming")
    black=spectrum(full,rec.fs,nominal,"Blackman")
    header="source,window,T_s,step_Hz,f1_Hz,offset_Hz,level_dB"
    for (name,peaks) in (("spectra",false),("peaks",true))
        csv(dir,name,header) do io
            for (source,v) in (("center",short),("full",hann),("sine",ref),("full",ham),("full",black))
                for i in (peaks ? v.ids : eachindex(v.d))
                    row(io,source,v.kind,v.duration,1/v.duration,v.f,v.d[i],v.level[i])
                end
            end
        end
    end
    csv(dir,"slip","source,slip_pct,left_Hz,right_Hz,offset_Hz") do io
        function emit(label,s)
            d=2hann.f*s
            row(io,label,100s,hann.f-d,hann.f+d,d)
        end
        foreach(s->emit("assumed",s/100),SLIP_PERCENT)
        ismissing(meta.rpm) || emit("measured",1-meta.rpm*POLE_PAIRS/(60hann.f))
    end
    spectral_plot(dir,"duration","Влияние длительности записи",[short,hann],["Центр","Вся запись"])
    spectral_plot(dir,"control","Проверка на синусоиде",[hann,ref],["Ток","Синусоида"])
    spectral_plot(dir,"windows","Влияние окна",[hann,ham,black],["Ханн","Хэмминг","Блэкман"])
    short,hann
end
