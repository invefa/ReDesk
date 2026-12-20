if event == "tap" then
  action(1)
  remember(1 - state)
end

if state == 1 then
  circle(0.8, 0.2, 0.08, 0xff65daab)
  transform(0, 0, 0.90, 0)
end
animate(160, 1)
