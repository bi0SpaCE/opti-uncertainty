function same = ou_training_equal(a,b,n)
% Explicit ARD vector and automatic scalar initialization are equivalent.
a.initial_kernel_parameters=ouinternal.ou_kernel_parameters(a,n);
b.initial_kernel_parameters=ouinternal.ou_kernel_parameters(b,n);
for field={'initial_length_scale','initial_signal_std'}
    if isfield(a,field{1}),a=rmfield(a,field{1});end
    if isfield(b,field{1}),b=rmfield(b,field{1});end
end
same=isequaln(orderfields(a),orderfields(b));
end
