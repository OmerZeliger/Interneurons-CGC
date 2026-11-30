function centerLine = patchErrorbar(x,y,error,color,alpha,varargin)
%% plot a transparent area to represent errorbars
% if error is a scalar, assume error is +/- that amount
% if error is a matrix, assume the error is already calculated (ie one
% column is +, the other column is -)
% the last arguments are parameters for plotting the line, such as line width

if nargin <= 4 || isempty(alpha)
    alpha = 0.1;
end
if nargin == 3 || isempty(color)
    color = [0 0 0];
end
[xs,ys] = patchErrorbarCalculator(x,y,error);
xs = xs(~isnan(ys)); ys = ys(~isnan(ys));

holdAlreadyOn = ishold;
patch(xs,ys,color,'FaceAlpha',alpha,'LineStyle','none');
hold on; %TODO: the function seems to just hold regardless
centerLine = plot(x,y,'Color',color,varargin{:});
if ~holdAlreadyOn
    hold off;
end
end

% generate a list of points for the patch function to use as errorbars
function [xs,ys] = patchErrorbarCalculator(x,y,error)
if size(x,2)>1
    x = x';
    y = y';
    error = error';
end
if(numel(error) == numel(x))
    error = vertcat(-error,flip(error));
else
    error = vertcat(error(:,1),flip(error(:,2)));
end

xs = vertcat(x,flip(x));
ys = vertcat(y,flip(y))+error;
end
