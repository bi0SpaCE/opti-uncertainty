function p = ou_kernel_parameters(g,n)
if ~isempty(g.initial_kernel_parameters)
    p=g.initial_kernel_parameters(:);
else
    scale=g.initial_length_scale;
    if isscalar(scale), scale=repmat(scale,n,1); end
    assert(numel(scale)==n,'initial_length_scale needs one value or one per input.');
    p=[scale(:);g.initial_signal_std];
end
assert(numel(p)==n+1 && all(isfinite(p)) && all(p>0), ...
    'ARD kernel parameters must contain one length scale per input and a signal standard deviation.');
end
