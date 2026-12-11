// A single full-screen WebGL2 program at a time. Used by the viewer and tests.
class StudyRenderer {
  constructor(canvas, floating = false) {
    const gl = canvas.getContext("webgl2", { antialias: false, preserveDrawingBuffer: true });
    if (!gl) throw Error("This browser has no WebGL2 context.");
    this.gl = gl;
    this.vertex = this.compile(gl.VERTEX_SHADER, `#version 300 es
      void main() {
        gl_Position = vec4(gl_VertexID == 1 ? 3. : -1., gl_VertexID == 2 ? 3. : -1., 0., 1.);
      }`);
    if (floating) {
      if (!gl.getExtension("EXT_color_buffer_float")) throw Error("Floating-point targets unavailable");
      this.target = gl.createFramebuffer();
      this.texture = gl.createTexture();
    }
  }

  compile(type, source) {
    const gl = this.gl;
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
      const log = gl.getShaderInfoLog(shader);
      gl.deleteShader(shader);
      throw Error(log);
    }
    return shader;
  }

  link(vertex, source) {
    const gl = this.gl;
    const shader = this.compile(gl.FRAGMENT_SHADER, source);
    const program = gl.createProgram();
    gl.attachShader(program, vertex);
    gl.attachShader(program, shader);
    gl.linkProgram(program);
    gl.deleteShader(shader);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
      const log = gl.getProgramInfoLog(program);
      gl.deleteProgram(program);
      throw Error(log);
    }
    return program;
  }

  load(source, receiver = null) {
    const gl = this.gl;
    const program = this.link(this.vertex, source);
    if (this.receiver) {
      gl.deleteTexture(this.receiver.map);
      gl.deleteFramebuffer(this.receiver.target);
      gl.deleteProgram(this.receiver.program);
    }
    this.receiver = null;
    if (receiver && gl.getExtension("EXT_color_buffer_float")) {
      try {
        this.receiver = this.createReceiver(receiver);
      } catch (error) {
        gl.deleteProgram(program);
        throw error;
      }
    }
    if (this.program) gl.deleteProgram(this.program);
    gl.useProgram(program);
    this.program = program;
    this.uniforms = new Map();
    for (let i = 0; i < gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); ++i) {
      const {name, type} = gl.getActiveUniform(program, i);
      this.uniforms.set(name, {type, location: gl.getUniformLocation(program, name)});
    }
  }

  // The interface studies project light packets onto a common 5.6-unit
  // square. Half floats support additive blending without EXT_float_blend.
  createReceiver({vertex, fragment}) {
    const gl = this.gl, size = 256;
    const vs = this.compile(gl.VERTEX_SHADER, vertex);
    let program;
    try { program = this.link(vs, fragment); } finally { gl.deleteShader(vs); }
    const map = gl.createTexture(), target = gl.createFramebuffer();
    gl.bindTexture(gl.TEXTURE_2D, map);
    gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA16F, size, size);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.bindFramebuffer(gl.FRAMEBUFFER, target);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, map, 0);
    const ready = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.target || null);
    gl.bindTexture(gl.TEXTURE_2D, null);
    if (!ready) {
      gl.deleteTexture(map);
      gl.deleteFramebuffer(target);
      gl.deleteProgram(program);
      return null;
    }
    const time = gl.getUniformLocation(program, "uTime");
    const angle = gl.getUniformLocation(program, "uLightAzimuth");
    return {program, map, target, size, time, angle};
  }

  updateReceiver(values) {
    const gl = this.gl, r = this.receiver, grid = 384;
    const time = r.time ? values.uTime || 0 : 0;
    const angle = values.uLightAzimuth || 0;
    // The camera, sample count and output size do not affect packet paths.
    if (r.lastTime !== time || r.lastAngle !== angle) {
      gl.bindFramebuffer(gl.FRAMEBUFFER, r.target);
      gl.viewport(0, 0, r.size, r.size);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      gl.useProgram(r.program);
      gl.uniform1i(gl.getUniformLocation(r.program, "uGrid"), grid);
      gl.uniform1f(gl.getUniformLocation(r.program, "uMapSize"), r.size);
      gl.uniform1f(r.time, time);
      gl.uniform1f(r.angle, angle);
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.ONE, gl.ONE);
      gl.drawArrays(gl.POINTS, 0, grid * grid);
      gl.disable(gl.BLEND);
      gl.bindFramebuffer(gl.FRAMEBUFFER, this.target || null);
      gl.viewport(0, 0, this.width, this.height);
      gl.useProgram(this.program);
      r.lastTime = time;
      r.lastAngle = angle;
    }
    gl.bindTexture(gl.TEXTURE_2D, r.map);
  }

  draw(width, height, values, read = false) {
    const gl = this.gl;
    if (width !== this.width || height !== this.height) {
      gl.canvas.width = width;
      gl.canvas.height = height;
      if (this.target) {
        gl.bindFramebuffer(gl.FRAMEBUFFER, this.target);
        gl.bindTexture(gl.TEXTURE_2D, this.texture);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, width, height, 0, gl.RGBA, gl.FLOAT, null);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, this.texture, 0);
        gl.bindTexture(gl.TEXTURE_2D, null);
        if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE)
          throw Error("Incomplete float framebuffer");
      }
      gl.viewport(0, 0, width, height);
      this.width = width;
      this.height = height;
    }
    if (this.receiver) this.updateReceiver(values);
    else if (this.uniforms.has("uReceiver")) gl.bindTexture(gl.TEXTURE_2D, null);
    const inputs = {...values, uResolution: [width, height], uHasReceiver: Boolean(this.receiver)};
    for (const [key, value] of Object.entries(inputs)) {
      if (!this.uniforms.has(key)) continue;
      const {type, location} = this.uniforms.get(key);
      if (type === gl.FLOAT_VEC2) gl.uniform2fv(location, value);
      else if (type === gl.FLOAT_VEC3) gl.uniform3fv(location, value);
      else if (type === gl.FLOAT) gl.uniform1f(location, value);
      else gl.uniform1i(location, value);
    }
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    if (read) {
      const ArrayType = this.target ? Float32Array : Uint8Array;
      const pixels = new ArrayType(width * height * 4);
      gl.readPixels(0, 0, width, height, gl.RGBA, this.target ? gl.FLOAT : gl.UNSIGNED_BYTE, pixels);
      const error = gl.getError();
      if (error || gl.isContextLost()) throw Error("WebGL error " + error);
      return pixels;
    }
  }
}
