if event == "move" then
  rect(0, 0.88, x, 0.12, 0.05, 0xff91bbff)
  circle(x, y, 0.05, 0xffffffff)
  remember(x)
elseif event == "release" then
  rect(0, 0.88, state, 0.12, 0.05, 0xff65daab)
end
