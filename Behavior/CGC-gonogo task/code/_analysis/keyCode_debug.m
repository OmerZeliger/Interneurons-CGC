% uncomment this line to ignore 'F22' key
%DisableKeysForKbCheck(133);
while 1
    
    [keyIsDown,~,keyCode] = KbCheck;
    if keyIsDown
        keys = find(keyCode);
        for i = 1:length(keys)
            fprintf('%s(%d) ',KbName(keys(i)),keys(i));
        end
        fprintf('\n');
    end
end
