function p = ou_tail(mu,sd,threshold,isLog,event)
upper=strcmp(event,'greater_than');
if isLog
    if threshold<=0,p=repmat(double(upper),size(mu));return;end
    threshold=log(threshold);
end
if upper,p=double(mu>threshold);else,p=double(mu<threshold);end
ids=sd>0;
if upper,p(ids)=0.5*erfc((threshold-mu(ids))./(sqrt(2)*sd(ids)));
else,p(ids)=0.5*erfc((mu(ids)-threshold)./(sqrt(2)*sd(ids)));end
end
