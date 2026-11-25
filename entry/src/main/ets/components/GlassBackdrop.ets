/**
 * 页面底层「弥散渐变光斑」。
 * 毛玻璃需要底下有内容才看得出来：纯黑/纯白死底色上做模糊等于没做。
 * 这里用「线性渐变 + 3 团低饱和径向光斑」铺底，不用 .blur()（规范禁止）。
 */
@ComponentV2
export struct GlassBackdrop {
  build() {
    Stack() {
      // 基础渐变
      Column()
        .width('100%').height('100%')
        .linearGradient({ angle: 155, colors: [[$r('app.color.bg_grad_top'), 0], [$r('app.color.bg_grad_bottom'), 1]] })
      // 光斑 1：左上（紫）
      Column()
        .width(420).height(420).borderRadius(210)
        .radialGradient({ center: ['50%', '50%'], radius: 210, colors: [[$r('app.color.glow_1'), 0], ['#00000000', 1]] })
        .position({ x: -120, y: -80 })
      // 光斑 2：右中（青）
      Column()
        .width(380).height(380).borderRadius(190)
        .radialGradient({ center: ['50%', '50%'], radius: 190, colors: [[$r('app.color.glow_2'), 0], ['#00000000', 1]] })
        .position({ x: 240, y: 620 })
      // 光斑 3：左下（粉）
      Column()
        .width(360).height(360).borderRadius(180)
        .radialGradient({ center: ['50%', '50%'], radius: 180, colors: [[$r('app.color.glow_3'), 0], ['#00000000', 1]] })
        .position({ x: -100, y: 1500 })
    }
    .width('100%').height('100%')
    .clip(true)
  }
}
