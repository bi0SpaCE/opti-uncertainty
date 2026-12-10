function [variance,diagnostic] = ou_latent_variance(gp,X,responseSD,relativeTolerance)
%OU_LATENT_VARIANCE Remove residual noise, with an exact-covariance fallback.
% Inputs use the GP predictor and response scales, before external rescaling.
% The fallback conditions on fitted hyperparameters and fixed trend estimates,
% as in MATLAB's exact GPR prediction equations. It adds no diagonal jitter.
% https://www.mathworks.com/help/stats/exact-gpr-method.html
validateattributes(responseSD,{'numeric'},{'column','real','finite','nonnegative'});
validateattributes(gp.Sigma,{'numeric'},{'scalar','real','finite','nonnegative'});
validateattributes(relativeTolerance,{'numeric'},{'scalar','real','finite','nonnegative'});
assert(numel(responseSD)==size(X,1),'Prediction variance/query size mismatch.');
variance = responseSD.^2-gp.Sigma^2;
tolerance = relativeTolerance*max(1,max(responseSD.^2));
diagnostic = struct('direct_recomputations',0,'roundoff_clips',0);
bad = variance < -tolerance;
if any(bad)
    % Recompute only the affected queries. Do not convert a material negative
    % result from the response-minus-noise subtraction directly to zero.
    assert(strcmpi(gp.PredictMethod,'exact'),'Variance recovery requires exact GP prediction.');
    assert(isempty(gp.PredictorLocation) && isempty(gp.PredictorScale), ...
        'Variance recovery expects externally scaled, nonstandardized predictors.');
    parameters = gp.KernelInformation.KernelParameters(:);
    nInputs = size(X,2);
    assert(numel(parameters)==nInputs+1 && all(isfinite(parameters)) && all(parameters>0), ...
        'Variance recovery requires valid ARD kernel parameters.');
    trainX = gp.X;
    assert(isnumeric(trainX) && size(trainX,2)==nInputs && ~isempty(trainX), ...
        'Variance recovery requires the full GP training predictors.');
    lengthScale = parameters(1:nInputs)'; signalVariance = parameters(end)^2;
    A = correlation(trainX,trainX,lengthScale,gp.KernelInformation.Name);
    A = (A+A')/2+(gp.Sigma/parameters(end))^2*eye(size(A,1));
    [L,status] = chol(A,'lower');
    assert(status==0,'OptiUncertainty:CovarianceFactorization', ...
        'Cannot factor GP covariance for latent variance recovery. Check fitted kernel and noise parameters.');
    cross = correlation(trainX,X(bad,:),lengthScale,gp.KernelInformation.Name);
    V = L\cross;
    recovered = signalVariance*(1-sum(V.^2,1))';
    recoveryTolerance = relativeTolerance*max(1,signalVariance);
    assert(all(isfinite(recovered)) && all(recovered>=-recoveryTolerance), ...
        'OptiUncertainty:InvalidLatentVariance', ...
        'Direct GP latent variance is invalid (minimum %.6g; tolerance %.6g). Check model conditioning.', ...
        min(recovered),recoveryTolerance);
    diagnostic.direct_recomputations = nnz(bad);
    diagnostic.roundoff_clips = nnz(recovered<0);
    variance(bad) = max(recovered,0);
end
diagnostic.roundoff_clips = diagnostic.roundoff_clips+nnz(variance<0);
variance = max(variance,0);
end

function K = correlation(A,B,lengthScale,name)
% Coordinate differences avoid cancellation in squared-distance identities.
r2 = zeros(size(A,1),size(B,1));
for k = 1:size(A,2)
    delta = (A(:,k)-B(:,k)')/lengthScale(k);
    r2 = r2+delta.^2;
end
switch lower(name)
    case 'ardsquaredexponential'
        K = exp(-r2/2);
    case 'ardexponential'
        K = exp(-sqrt(r2));
    case 'ardmatern32'
        t = sqrt(3*r2); K = (1+t).*exp(-t);
    case 'ardmatern52'
        t = sqrt(5*r2); K = (1+t+5*r2/3).*exp(-t);
    otherwise
        error('Unsupported kernel for latent variance recovery: %s.',name);
end
end
