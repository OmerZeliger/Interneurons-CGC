function pc = percentCorrect(targets,responses)
targets = logical(targets);
responses = logical(responses);
pc = sum(targets==responses) / length(targets);
end