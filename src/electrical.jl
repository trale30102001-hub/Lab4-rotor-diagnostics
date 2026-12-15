rms(x) = sqrt(mean(abs2,x))
ratio(a,b) = b==0 ? missing : a/b
power(x) = x[1].*x[3] .+ x[2].*x[4]

function totals(x)
    u,v,i,j = rms.(x)
    p = mean(power(x))
    s = u*i+v*j
    (;u,v,i,j,ieq=hypot(i,j)/sqrt(2),p,s,pf=ratio(p,s))
end

function sequence(x)
    a = cispi(2/3)
    plus = abs(x[1]+a*x[2]+a^2*x[3])/3
    minus = abs(x[1]+a^2*x[2]+a*x[3])/3
    (plus,minus,ratio(100minus,plus),ratio(100min(plus,minus),max(plus,minus)))
end

function phases(dir,x,fs,f)
    u,v,i,j=x
    b=-(u+v)/3
    volt=(u+b,b,v+b)
    amp=(i,-i-j,j)
    w=cispi.((-2f/fs).*(0:length(u)-1))
    phasor(z)=sqrt(2)*mean(z.*w)
    U=phasor.(volt)
    I=phasor.(amp)
    csv(dir,"phases","phase,U_V,I_A,P_W,lag_deg") do io
        for k in 1:3
            row(io,"ABC"[k],rms(volt[k]),rms(amp[k]),mean(volt[k].*amp[k]),rad2deg(angle(U[k]*conj(I[k]))))
        end
    end
    csv(dir,"sequence","signal,positive,negative,neg_to_pos_pct,weak_to_strong_pct") do io
        row(io,"U",sequence(U)...)
        row(io,"I",sequence(I)...)
    end
    # Relative to MAP: D keeps the assignments, S swaps the currents.
    csv(dir,"polarity","order,signA,signC,P_W,IB_A,angle_AC_deg,weak_to_strong_pct") do io
        for (code,k,l) in (("D",1,3),("S",3,1)), sa in (1,-1), sc in (1,-1)
            ia,ic=sa*I[k],sc*I[l]
            p=sa*mean(u.*amp[k])+sc*mean(v.*amp[l])
            row(io,code,sa,sc,p,rms(sa*amp[k]+sc*amp[l]),abs(rad2deg(angle(ia*conj(ic)))),last(sequence((ia,-ia-ic,ic))))
        end
    end
end

# Rectangular window with an integer number of cycles. DC and Nyquist appear once.
function harmonics(dir,rec,f,T)
    fs=rec.fs
    periods=round(Int,T*f)
    while periods>0 && 2round(Int,periods*fs/(2f))>rec.n
        periods-=1
    end
    periods>0 || error("Нет полного периода")
    n=2round(Int,periods*fs/(2f))
    start=(rec.n-n)÷2+1
    x=map(y->y[start:start+n-1],rec.x)
    t=totals(x)
    F=map(y->rfft(y)/n,x)
    function bin(k)
        a,b,c,d=getindex.(F,k+1)
        w=(k==0 || k==n÷2) ? 1 : 2
        C=w*(a*conj(c)+b*conj(d))
        S=w*(abs(a*c)+abs(b*d))
        real(C),S,sqrt(max(0,S^2-real(C)^2)),imag(C)
    end
    count=(n÷2-1)÷periods
    active=Float64[]
    csv(dir,"harmonics","h,k,Hz,P_W,Sa_VA,Q_triangle_var,ImC_var") do io
        for h in 1:count
            k=periods*h
            vals=bin(k)
            row(io,h,k,k*fs/n,vals...)
            push!(active,first(vals))
        end
    end
    dc=bin(0)[1]
    other=sum((bin(k)[1] for k in 1:n÷2-1 if k%periods!=0);init=0.0)
    ny=bin(n÷2)[1]
    err=t.p-(dc+sum(active)+other+ny)
    abs(err)<1e-7*max(1,t.s) || error("Нарушен баланс мощности")
    csv(dir,"balance","start,N,T_s,cycles,f_grid_Hz,orders,P_W,Sa_VA,PF,DC_W,harmonics_W,other_W,Nyquist_W,error_W") do io
        row(io,start,n,n/fs,periods,periods*fs/n,count,t.p,t.s,t.pf,dc,sum(active),other,ny,err)
    end
    m=min(25,count)
    plot_svg(dir,"harmonics","Активная мощность гармоник","Порядок h","P, Вт",[(1:m,active[1:m],"Pₕ")];bars=true)
end
