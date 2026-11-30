function [dist,correspondingX,curvePosition] = distFromCurve(curve,points,eq,reorder,weight)
% curve = x-column (:,1) and y-column (:,2)
% points has a similar format

if ~exist('weight','var') || isempty(weight)
    weight = ones(size(points,1));
end

if isempty(curve)
    curveX = linspace(min(points(:,1))-(range(points(:,1))/2),max(points(:,1))+range(points(:,1)),3000);
    curveY = eq(curveX);
    curve = [curveX' curveY'];
end

% normalize so x and y points have the same range
normCurve = (curve-mean(points,1,'Weights',weight))./std(points,weight,1);
normPoints = (points-mean(points,1,'Weights',weight))./std(points,weight,1);

[dist,idx] = pdist2(normCurve,normPoints,'euclidean','Smallest',1);

% determine if points are above or below the curve
underCurve = eq(points(:,1)) > points(:,2);
dist(underCurve) = dist(underCurve) * -1;

% what is the position on the curve the points are closest to?
correspondingX = curve(idx,1); 

% calculate the x-position of each point if the curve were pulled flat
curveDistance = [0; cumsum(sqrt(sum(diff(curve,[],1).^2,2)))];
curvePosition = curveDistance(idx,1);

% reorder points so they're sorted in curve space
if exist('reorder','var') && reorder
    [correspondingX,idx] = sort(correspondingX);
    dist = dist(idx);
    curvePosition = curvePosition(idx);
end

end