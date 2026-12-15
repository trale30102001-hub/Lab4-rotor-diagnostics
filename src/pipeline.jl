row(io,items...)=println(io,join((ismissing(x) ? "" : string(x) for x in items),","))
function csv(write_rows,dir,name,header)
    open(joinpath(dir,name*".csv"),"w") do io
        println(io,header)
        write_rows(io)
    end
end

function process(dir,files,lab,run,hz,meta)
    mkpath(dir)
    rec=load_record(files,MAP[lab])
    fs=rec.fs
    n=min(rec.n,round(Int,COMMON_SECONDS*fs))
    n*hz/fs>=2.9 || error("Для спектра нужно не менее трёх периодов")
    start=(rec.n-n)÷2+1
    part=map(y->y[start:start+n-1],rec.x)
    center=totals(part)
    full=totals(rec.x)
    csv(dir,"inputs","channel,filename,sha256") do io
        for c in 1:4
            row(io,c,basename(files[c]),bytes2hex(open(sha256,files[c])))
        end
    end
    csv(dir,"power","interval,start_index,t0_s,N,fs_Hz,T_s,UAB_V,UCB_V,IA_A,IC_A,Ieq_A,P_W,Sa_VA,PF") do io
        row(io,"full",1,rec.start,rec.n,fs,rec.n/fs,values(full)...)
        row(io,"center",start,rec.start+(start-1)/fs,n,fs,n/fs,values(center)...)
    end
    short,hann=spectral_report(dir,rec,part,hz,meta)
    phases(dir,part,fs,short.f)
    harmonics(dir,rec,short.f,n/fs)
    raw_plots(dir,rec,MAP[lab])
    waveforms(dir,rec,short.f)
    (;lab,run,center,full,short,hann,meta)
end

function compare_records(dir,records,hz,synthetic)
    pairs=[(a,b) for a in records for b in records if a.lab=="LR3" && b.lab=="LR4" &&
        isapprox(a.short.duration,b.short.duration;atol=1e-5)]
    distance(p)=abs(p[1].full.ieq-p[2].full.ieq)/max(p[1].full.ieq,p[2].full.ieq)
    sort!(pairs,by=distance)
    csv(dir,"pairs","LR3,LR4,relative_Ieq_difference_pct,delta_P_center_W") do io
        for (a,b) in pairs
            row(io,a.run,b.run,100distance((a,b)),b.center.p-a.center.p)
        end
    end
    open(joinpath(dir,"report.md"),"w") do io
        println(io,"# Анализ при $hz Гц\n")
        synthetic && println(io,"**Синтетический пример. Не использовать как экспериментальные данные.**\n")
        println(io,"| Серия | № | f₁ центра, Гц | I пары за всю запись, А | P центра, Вт | Графики |")
        println(io,"|---|---:|---:|---:|---:|---|")
        for r in records
            path="$(r.lab)_$(r.run)"
            @printf(io,"| %s | %d | %.4f | %.4f | %.4f | [Длительность](%s/duration.svg) · [Синусоида](%s/control.svg) · [Окна](%s/windows.svg) |\n",r.lab,r.run,r.short.f,r.full.ieq,r.center.p,path,path,path)
        end
        if isempty(pairs)
            println(io,"\nНет пары с одинаковой длительностью. Проверьте issues.csv и настройки.")
            return
        end
        a,b=first(pairs)
        spectral_plot(dir,"comparison","Сравнение при $hz Гц",[a.short,b.short],["ЛР3 № $(a.run)","ЛР4 № $(b.run)"])
        println(io,"\nПо близости действующих значений пары токов предварительно выбраны ЛР3 № $(a.run) и ЛР4 № $(b.run).")
        @printf(io,"\nОбщий интервал %.4f с. Шаг ДПФ %.3f Гц. Разность P (ЛР4 − ЛР3) %.4f Вт.\n",b.short.duration,1/b.short.duration,b.center.p-a.center.p)
        println(io,"\n![Спектры](comparison.svg)\n")
        println(io,"Проверьте фазировку, скорость и нагрузку. Сравните максимумы с синусоидой и расчётными частотами в slip.csv. Повторяемость проверяйте на независимых записях при одинаковой нагрузке. Близость токов не доказывает одинаковую нагрузку.")
    end
end

function analyze(root,out,frequencies=Float64[];synthetic=false)
    groups=discover(root)
    meta=synthetic ? Dict() : metadata(joinpath(@__DIR__,"..","measurements.csv"))
    available=sort(unique(first.(collect(keys(groups)))))
    chosen=isempty(frequencies) ? available : unique(frequencies)
    all(in(available),chosen) || error("Доступные частоты: $available")
    mkpath(out)
    count=0
    open(joinpath(out,"issues.csv"),"w") do issues
        row(issues,"Hz,series,run,message")
        csv(out,"summary","Hz,series,run,T_center_s,f_center_Hz,T_full_s,f_full_Hz,Ieq_full_A,P_center_W,Sa_center_VA,PF_center,rpm,torque_Nm") do io
            for hz in chosen
                folder=joinpath(out,@sprintf("%gHz",hz))
                mkpath(folder)
                records=NamedTuple[]
                for key in sort(collect(keys(groups)))
                    f,lab,r=key
                    f==hz || continue
                    println("$hz Hz / $lab / $r")
                    info=get(meta,key,(rpm=missing,torque=missing))
                    try
                        v=process(joinpath(folder,"$(lab)_$r"),groups[key],lab,r,hz,info)
                        push!(records,v)
                        row(io,hz,lab,r,v.short.duration,v.short.f,v.hann.duration,v.hann.f,
                            v.full.ieq,v.center.p,v.center.s,v.center.pf,info.rpm,info.torque)
                        count+=1
                    catch e
                        e isa InterruptException && rethrow()
                        msg=replace(sprint(showerror,e),','=>';','\n'=>' ')
                        row(issues,hz,lab,r,msg)
                        @warn msg
                    end
                end
                compare_records(folder,records,hz,synthetic)
            end
        end
    end
    count>0 || error("Нет обработанных записей. См. $out/issues.csv")
    println("Готово: $count. Папка: $out")
    count
end

function main(args)
    synthetic="--demo" in args
    root=joinpath(@__DIR__,"..",synthetic ? "demo_data" : "data")
    out=joinpath(@__DIR__,"..",synthetic ? "demo_results" : "results")
    if synthetic
        root=mktempdir()
        demo(root)
    end
    selected=[parse(Float64,x) for x in args if x!="--demo"]
    # Never mix old results with a new run.
    dest=out
    i=1
    while ispath(dest)
        i+=1
        dest=out*"_$i"
    end
    analyze(root,dest,selected;synthetic)
end
