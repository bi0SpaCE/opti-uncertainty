function p = ou_uniform_exceedance(Y,threshold)
a=Y(1:end-1,:)-threshold;b=Y(2:end,:)-threshold;
fraction=double(a>0 & b>0);falling=a>0 & b<=0;rising=a<=0 & b>0;
fraction(falling)=a(falling)./(a(falling)-b(falling));
fraction(rising)=b(rising)./(b(rising)-a(rising));
p=sum(fraction,1)/(size(Y,1)-1);
end
