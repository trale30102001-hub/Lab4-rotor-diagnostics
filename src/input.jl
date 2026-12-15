# Each source folder contains one series and a subfolder per nominal frequency.
function discover(root)
    groups = Dict{Tuple{Float64,String,Int},Dict{Int,String}}()
    for (lab, aliases) in SERIES, folder in aliases
        base = joinpath(root, folder)
        isdir(base) || continue
        for dir in readdir(base)
            m = match(r"(?i)^([0-9]+(?:[.,][0-9]+)?)\s*(?:hz|гц)?$", dir)
            isnothing(m) && continue
            hz = parse(Float64, replace(m[1], ','=>'.'))
            path = joinpath(base, dir)
            isdir(path) || continue
            for file in readdir(path)
                endswith(lowercase(file), ".mat") || continue
                tag = match(r"(?i)C([1-4])_(\d+)\.mat$", file)
                isnothing(tag) && error("Не распознано имя файла: $path/$file")
                ch, run = parse.(Int, tag.captures)
                files = get!(groups, (hz,lab,run), Dict{Int,String}())
                haskey(files,ch) && error("Дубликат канала: $path/$file")
                files[ch] = joinpath(path,file)
            end
        end
    end
    isempty(groups) && error("Нет MAT в $root. См. README или запустите --demo.")
    groups
end

function load_record(files, order)
    length(files)==4 || error("Нужны C1–C4. Есть каналы $(sort(collect(keys(files))))")
    sort(abs.(collect(order))) == 1:4 || error("Проверьте MAP в settings.jl")
    signals = Vector{Float64}[]
    time = Float64[]
    for ch in 1:4
        raw = Dict(replace(k,"\0"=>"")=>v for (k,v) in matread(files[ch]))
        t = Float64.(vec(raw["C$(ch)_time"]))
        x = Float64.(vec(raw["C$(ch)_data"]))
        unit = uppercase(strip(replace(String(raw["Vertical_unit"]),"\0"=>"")))
        voltage = ch in abs.(order[1:2])
        unit in (voltage ? ("V","В") : ("A","А")) || error("C$ch: единица $unit не соответствует MAP")
        length(x)==length(t)>=100 && all(isfinite,x) || error("C$ch: недопустимые отсчёты")
        ch==1 && (time=t)
        t==time || error("C$ch: временные шкалы различаются")
        lo,hi = extrema(x)
        hi-lo > (voltage ? MIN_VOLTAGE_SPAN : 0) || error("C$ch: малый размах $(hi-lo) $unit")
        push!(signals,x)
    end
    dt = (last(time)-first(time))/(length(time)-1)
    dt>0 && maximum(abs.(diff(time).-dt)) < dt*1e-5 || error("Проверьте шаг времени (секунды)")
    fs = 1/dt
    isapprox(fs,round(fs);rtol=1e-8) && (fs=round(fs))
    x = map(k -> k>0 ? signals[k] : -signals[-k],order)
    (;x,fs,start=first(time),n=length(time))
end

function metadata(path)
    meta = Dict{Tuple{Float64,String,Int},NamedTuple}()
    isfile(path) || return meta
    for line in readlines(path)[2:end]
        isempty(strip(line)) && continue
        f,lab,r,rpm,torque = strip.(split(line,','))
        val(s) = isempty(s) ? missing : parse(Float64,s)
        meta[(parse(Float64,f),lab,parse(Int,r))] = (rpm=val(rpm),torque=val(torque))
    end
    meta
end
