/**
 * 页面底层弥散渐变。为了滚动跟手，这里只用一层线性渐变（不用径向光斑、不用 blur）。
 */
@ComponentV2
export struct GlassBackdrop {
  build() {
    Column()
      .width('100%').height('100%')
      .linearGradient({
        angle: 155,
        colors: [[$r('app.color.bg_grad_top'), 0], [$r('app.color.glow_2'), 0.55], [$r('app.color.bg_grad_bottom'), 1]]
      })
  }
}
