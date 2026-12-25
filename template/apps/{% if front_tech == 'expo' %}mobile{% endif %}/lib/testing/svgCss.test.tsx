import { render } from '@testing-library/react-native';
import { SvgCss } from 'react-native-svg/css';

// react-native-svg/css loads css-select and its dependencies, shipped as ES
// modules only: Jest must compile them (transformIgnorePatterns, jest.config.js).
it('applies the style sheet of an SVG', async () => {
  const xml =
    '<svg viewBox="0 0 9 9"><style>g > .mark{opacity:0.5}</style><g><rect class="mark" width="9" height="9"/></g></svg>';
  const view = await render(<SvgCss xml={xml} />);
  expect(JSON.stringify(view.toJSON())).toContain('"opacity":0.5');
});
